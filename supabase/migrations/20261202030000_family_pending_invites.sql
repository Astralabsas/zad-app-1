-- E27b: دعوة معلّقة تشيل نوع الفرد وسنة ميلاده من شيت الإضافة لحد ما يدخل بالكود.
--
-- الدعوة الحقيقية = invite_code على family_groups (كود واحد للعيلة)، فمفيش مدعو معروف قبل ما حد يدخل. الحل: الداعي
-- بيسجّل «دعوة معلّقة» (النوع + السنة اختياريين) بـzad_family_invite_prepare قبل ما يبعت الكود، ولما حد يدخل (INSERT على
-- family_members) تريجر بياخد **أقدم** دعوة معلّقة لسه صالحة في نفس العيلة ويطبّق عليها: member_kind وbirth_year، والداعي
-- (invited_by) = اللي جهّز الدعوة (أدق من اللي لفّ الكود)، وبيعلّمها مستهلكة. دعوات من غير جاهزة = زي الأول (السمات null).
-- الترتيب FIFO حسب created_at (clock_timestamp عشان دعوتين في نفس الترانزاكشن يتفرقوا)، وصلاحيتها ١٤ يوم، وأقصى ٢٠ معلّقة لكل عيلة. مفيش منطق في Dart: الشيت بيبعت النوع والسنة بس.
--
-- الأمان: RLS مفعّل؛ مفيش insert/update/delete من العميل خالص. القراية للأدمن أو اللي جهّز الدعوة. family_id من العميل
-- مابيتصدقش: لازم المنادي عضو فيها. القاصر مايدعيش. مفيش فلوس في الدعوة.
-- بيتعدّى على trigger family_members_traits_guard لأنه BEFORE INSERT والحارس BEFORE UPDATE.

create table if not exists public.family_pending_invites (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  invited_by uuid not null,
  member_kind text,
  birth_year integer,
  created_at timestamptz not null default clock_timestamp(),
  used_at timestamptz,
  used_by uuid,
  constraint family_pending_invites_kind_check
    check (member_kind is null or member_kind in ('parent', 'spouse', 'child', 'elder', 'relative', 'other')),
  constraint family_pending_invites_year_check
    check (birth_year is null or birth_year between 1900 and 2100)
);
create index if not exists family_pending_invites_open_idx
  on public.family_pending_invites (family_id, created_at) where used_at is null;

alter table public.family_pending_invites enable row level security;
drop policy if exists family_pending_invites_select on public.family_pending_invites;
create policy family_pending_invites_select on public.family_pending_invites for select using (
  invited_by = (select auth.uid())
  or exists (select 1 from public.family_members m
              where m.family_id = family_pending_invites.family_id
                and m.user_id = (select auth.uid()) and m.role = 'admin'));
revoke insert, update, delete on public.family_pending_invites from anon, authenticated;

create or replace function public.zad_family_invite_prepare(
  p_family uuid, p_kind text default null, p_birth_year integer default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if not exists (select 1 from public.family_members where family_id = p_family and user_id = v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if public.zad_is_minor_user(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  if p_kind is not null and p_kind not in ('parent', 'spouse', 'child', 'elder', 'relative', 'other') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_kind');
  end if;
  if p_birth_year is not null and p_birth_year not between 1900 and 2100 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_birth_year');
  end if;
  -- القديم المنتهي بيتنضّف، وبعدها السقف.
  delete from public.family_pending_invites
   where family_id = p_family and used_at is null and created_at < now() - interval '14 days';
  if (select count(*) from public.family_pending_invites where family_id = p_family and used_at is null) >= 20 then
    return jsonb_build_object('ok', false, 'reason', 'too_many');
  end if;
  insert into public.family_pending_invites (family_id, invited_by, member_kind, birth_year)
  values (p_family, v_uid, p_kind, p_birth_year) returning id into v_id;
  return jsonb_build_object('ok', true, 'invite_id', v_id);
end;
$$;
revoke all on function public.zad_family_invite_prepare(uuid, text, integer) from public, anon;
grant execute on function public.zad_family_invite_prepare(uuid, text, integer) to authenticated;

-- لما فرد جديد يدخل: أقدم دعوة معلّقة صالحة في عيلته. اسم التريجر بعد family_members_record_inviter (أبجدياً)
-- فالداعي المسجّل هنا بيغلب على اللي لفّ الكود.
create or replace function public.zad_family_members_use_pending_invite()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_inv public.family_pending_invites%rowtype;
begin
  if new.user_id is null then return new; end if;
  select * into v_inv from public.family_pending_invites
   where family_id = new.family_id and used_at is null
     and created_at >= now() - interval '14 days'
     and invited_by is distinct from new.user_id
   order by created_at, id limit 1
   for update skip locked;
  if not found then return new; end if;
  new.member_kind := coalesce(new.member_kind, v_inv.member_kind);
  new.birth_year := coalesce(new.birth_year, v_inv.birth_year);
  new.invited_by := v_inv.invited_by;
  update public.family_pending_invites set used_at = now(), used_by = new.user_id where id = v_inv.id;
  return new;
end;
$$;
drop trigger if exists family_members_use_pending_invite on public.family_members;
create trigger family_members_use_pending_invite
  before insert on public.family_members
  for each row execute function public.zad_family_members_use_pending_invite();
