-- 2.4 الانضمام بموافقة (قرار المالك ١٣/١٢): كود العيلة العام مابقاش بيدخّل حد لوحده، وكل دعوة مربوطة بشخص.
--  * دعوة شخصية: family_pending_invites.token (ZAD-XXXX-XX). اللي يدخل بيها = موافق عليه مسبقاً من الداعي: صف العضو
--    بنوع الدعوة وسنتها، وطفل (نوع child أو أقل من ١٨ سنة) يبقى role 'child'.
--  * كود العيلة العام: طلب انضمام (family_join_requests) والأدمن بيوافق/يرفض بـzad_family_join_decide ويختار النوع.
--  * R9: التريجر مابقاش ياخد «أقدم دعوة» لأي حد يدخل؛ بيطبّق بس الدعوة اللي zad_join_family مرّرها في إعداد الترانزاكشن.
-- الرجوع: revert. الجدول والعمود الجديدين مالهمش قارئ في الكود القديم، وتوقيع zad_join_family ماتغيّرش.
-- لو اتبعت من تطبيق قديم: الرد ok=true مع pending=true، والتطبيق القديم بيقرا العضوية تاني ويلاقيها فاضية فيعرض رسالة خطأ بدل ما يقع.

alter table public.family_pending_invites add column if not exists token text;
create unique index if not exists family_pending_invites_token_key on public.family_pending_invites (token) where token is not null;

create table if not exists public.family_join_requests (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  alias text,
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by uuid references auth.users(id) on delete cascade,
  decision text,
  constraint family_join_requests_decision_check check (decision is null or decision in ('approved', 'rejected'))
);
create unique index if not exists family_join_requests_one_open_idx
  on public.family_join_requests (family_id, user_id) where decision is null;

alter table public.family_join_requests enable row level security;
drop policy if exists family_join_requests_select on public.family_join_requests;
create policy family_join_requests_select on public.family_join_requests for select using (
  user_id = (select auth.uid())
  or exists (select 1 from public.family_members m
              where m.family_id = family_join_requests.family_id
                and m.user_id = (select auth.uid()) and m.role = 'admin'));
revoke insert, update, delete on public.family_join_requests from anon, authenticated;

-- ── الدعوة الشخصية ──────────────────────────────────────────────────────────

create or replace function public.zad_family_invite_prepare(
  p_family uuid, p_kind text default null, p_birth_year integer default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
  v_token text;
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
  delete from public.family_pending_invites
   where family_id = p_family and used_at is null and created_at < now() - interval '14 days';
  if (select count(*) from public.family_pending_invites where family_id = p_family and used_at is null) >= 20 then
    return jsonb_build_object('ok', false, 'reason', 'too_many');
  end if;
  loop
    v_token := 'ZAD-'
      || (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '')
            from generate_series(1, 4))
      || '-'
      || (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '')
            from generate_series(1, 2));
    exit when not exists (select 1 from public.family_pending_invites where token = v_token);
  end loop;
  insert into public.family_pending_invites (family_id, invited_by, member_kind, birth_year, token)
  values (p_family, v_uid, p_kind, p_birth_year, v_token) returning id into v_id;
  return jsonb_build_object('ok', true, 'invite_id', v_id, 'token', v_token);
end;
$$;
revoke all on function public.zad_family_invite_prepare(uuid, text, integer) from public, anon;
grant execute on function public.zad_family_invite_prepare(uuid, text, integer) to authenticated;

-- التريجر: الدعوة اللي zad_join_family حدّدتها بس (R9). أي إدخال تاني (إنشاء عيلة، موافقة أدمن) من غير دعوة.
create or replace function public.zad_family_members_use_pending_invite()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_inv public.family_pending_invites%rowtype;
  v_id uuid := nullif(current_setting('zad.invite_id', true), '')::uuid;
begin
  if new.user_id is null or v_id is null then return new; end if;
  select * into v_inv from public.family_pending_invites
   where id = v_id and family_id = new.family_id and used_at is null
   for update;
  if not found then return new; end if;
  new.member_kind := coalesce(new.member_kind, v_inv.member_kind);
  new.birth_year := coalesce(new.birth_year, v_inv.birth_year);
  new.invited_by := v_inv.invited_by;
  update public.family_pending_invites set used_at = now(), used_by = new.user_id where id = v_inv.id;
  return new;
end;
$$;

-- ── الانضمام ────────────────────────────────────────────────────────────────

create or replace function public.zad_join_family(p_invite_code text, p_alias text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_code text;
  v_family uuid;
  v_mine record;
  v_member uuid;
  v_inv public.family_pending_invites%rowtype;
  v_alias text;
  v_request uuid;
  v_role text := 'member';
  v_admin uuid;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  if (select count(*) from public.zad_family_join_attempts
      where user_id = v_uid and not succeeded
        and attempted_at > now() - interval '1 hour') >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'too_many_attempts');
  end if;

  v_code := upper(regexp_replace(coalesce(p_invite_code, ''), '\s', '', 'g'));
  if v_code <> '' and v_code !~ '^ZAD-' then
    v_code := 'ZAD-' || v_code;
  end if;

  -- دعوة شخصية؟ (ZAD-XXXX-XX)
  select * into v_inv from public.family_pending_invites
   where token = v_code and used_at is null and created_at >= now() - interval '14 days';
  if found then
    v_family := v_inv.family_id;
  else
    select id into v_family from public.family_groups where upper(invite_code) = v_code;
  end if;
  if v_family is null then
    insert into public.zad_family_join_attempts (user_id, succeeded) values (v_uid, false);
    return jsonb_build_object('ok', false, 'reason', 'invalid_code');
  end if;

  select id, family_id into v_mine from public.family_members where user_id = v_uid;
  if v_mine.family_id = v_family then
    return jsonb_build_object(
      'ok', true, 'family_id', v_family, 'member_id', v_mine.id, 'already', true);
  end if;
  if v_mine.family_id is not null then
    return jsonb_build_object('ok', false, 'reason', 'already_in_family');
  end if;

  v_alias := coalesce(nullif(btrim(p_alias), ''),
                      (select nullif(btrim(u.name), '') from public.zad_users u where u.id = v_uid),
                      'فرد من العيلة');

  if v_inv.id is not null then
    -- موافقة الداعي سابقة: يدخل بنوع الدعوة. الداعي مايدخلش بدعوة نفسه.
    if v_inv.invited_by = v_uid then
      return jsonb_build_object('ok', false, 'reason', 'own_invite');
    end if;
    if v_inv.member_kind = 'child'
       or (v_inv.birth_year is not null
           and v_inv.birth_year > extract(year from now())::int - 18) then
      v_role := 'child';
    end if;
    perform set_config('zad.invite_id', v_inv.id::text, true);
    insert into public.family_members (family_id, user_id, role, alias, zad_id)
    values (v_family, v_uid, v_role, v_alias, public.zad_family_member_code())
    returning id into v_member;
    perform set_config('zad.invite_id', '', true);
    insert into public.zad_family_join_attempts (user_id, succeeded) values (v_uid, true);
    perform public.zad_inventory_backfill_on_family_join(v_family);
    return jsonb_build_object('ok', true, 'family_id', v_family, 'member_id', v_member);
  end if;

  -- كود العيلة العام: طلب، مش عضوية.
  select id into v_request from public.family_join_requests
   where family_id = v_family and user_id = v_uid and decision is null;
  if v_request is null then
    insert into public.family_join_requests (family_id, user_id, alias)
    values (v_family, v_uid, v_alias) returning id into v_request;
    for v_admin in select user_id from public.family_members
                    where family_id = v_family and role = 'admin' and user_id is not null loop
      insert into public.app_notifications (user_id, title, message, dedupe_key, source)
      values (v_admin, 'طلب انضمام للعيلة', v_alias || ' عايز ينضم للعيلة. وافق أو ارفض من شاشة العيلة.',
              'join_req:' || v_request::text, 'family_join');
    end loop;
  end if;
  insert into public.zad_family_join_attempts (user_id, succeeded) values (v_uid, true);
  return jsonb_build_object('ok', true, 'pending', true, 'request_id', v_request, 'family_id', v_family);
end;
$$;
revoke all on function public.zad_join_family(text, text) from public, anon;
grant execute on function public.zad_join_family(text, text) to authenticated;

create or replace function public.zad_family_join_decide(
  p_request uuid, p_approve boolean, p_kind text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_req public.family_join_requests%rowtype;
  v_member uuid;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_kind is not null and p_kind not in ('parent', 'spouse', 'child', 'elder', 'relative', 'other') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_kind');
  end if;
  select * into v_req from public.family_join_requests where id = p_request for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if not exists (select 1 from public.family_members
                  where family_id = v_req.family_id and user_id = v_uid and role = 'admin') then
    return jsonb_build_object('ok', false, 'reason', 'not_an_admin');
  end if;
  if v_req.decision is not null then
    return jsonb_build_object('ok', false, 'reason', 'already_decided');
  end if;

  if p_approve then
    if exists (select 1 from public.family_members where user_id = v_req.user_id) then
      update public.family_join_requests set decision = 'rejected', decided_at = now(), decided_by = v_uid
       where id = p_request;
      return jsonb_build_object('ok', false, 'reason', 'already_in_family');
    end if;
    insert into public.family_members (family_id, user_id, role, alias, zad_id, member_kind, invited_by)
    values (v_req.family_id, v_req.user_id,
            case when p_kind = 'child' then 'child' else 'member' end,
            coalesce(v_req.alias, 'فرد من العيلة'), public.zad_family_member_code(), p_kind, v_uid)
    returning id into v_member;
    perform public.zad_inventory_backfill_on_family_join(v_req.family_id);
  end if;

  update public.family_join_requests
     set decision = case when p_approve then 'approved' else 'rejected' end,
         decided_at = now(), decided_by = v_uid
   where id = p_request;
  insert into public.app_notifications (user_id, title, message, dedupe_key, source)
  values (v_req.user_id,
          case when p_approve then 'انضمامك اتقبل' else 'طلب الانضمام اترفض' end,
          case when p_approve then 'بقيت في العيلة. افتح الشاشة تلاقي كل حاجة.'
               else 'الأدمن ماوافقش على طلب انضمامك.' end,
          'join_dec:' || p_request::text, 'family_join');
  return jsonb_build_object('ok', true, 'approved', p_approve, 'member_id', v_member);
end;
$$;
revoke all on function public.zad_family_join_decide(uuid, boolean, text) from public, anon;
grant execute on function public.zad_family_join_decide(uuid, boolean, text) to authenticated;

-- فحص إنتاج: الجدول والعمود والدالتين موجودين (ينتهي بـraise عشان مايكتبش حاجة لو اتشغّل يدوي).
do $$
begin
  perform 1 from information_schema.columns
   where table_schema = 'public' and table_name = 'family_pending_invites' and column_name = 'token';
  if not found then raise exception 'token column missing'; end if;
  perform 'public.family_join_requests'::regclass;
  perform 'public.zad_family_join_decide(uuid, boolean, text)'::regprocedure;
end $$;
