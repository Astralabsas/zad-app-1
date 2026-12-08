-- خطة v2 بند ١.١: ربط family_members (عضوية الحساب) بـzad_household_members (الشخص) من غير دمج.
-- كل حساب بالغ ياخد صف شخص لكل فرد تاني في عيلته، وصف «أنا» يتربط بعضويته. حساب الطفل صفه بس.
--
-- صفوف المزامنة بتسيب linked_user_id فاضي عن قصد: «جرعة فاتت للوليّ» و«مين قاصر» وغيرهم بيربطوا بالعمود ده،
-- وملؤه كان هيخلي كل بالغ في العيلة «وليّ». الربط بـfamily_member_id بس.
-- الخروج من العيلة (ومنه مسح الحساب): الصف بيتأرشف والاسم وسنة الميلاد بيتمسحوا؛ مابيتمسحش لأن الأحداث بتشاور عليه.
-- الرجوع: supabase/deferred/20261231870000_family_persons_rollback.sql

alter table public.zad_household_members
  add column if not exists family_member_id uuid references public.family_members(id) on delete set null,
  add column if not exists synced_from_family boolean not null default false;

create unique index if not exists zad_household_members_one_per_family_member
  on public.zad_household_members (user_id, family_member_id) where family_member_id is not null;

create or replace function public.zad_sync_family_persons(p_family uuid)
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_me record;
  v_other record;
  v_kind text;
  v_name text;
begin
  for v_me in
    select m.id, m.user_id, m.role from public.family_members m
     where m.family_id = p_family and m.user_id is not null
       and exists (select 1 from auth.users u where u.id = m.user_id)
  loop
    perform public.zad_self_member(v_me.user_id);
    update public.zad_household_members h set family_member_id = v_me.id
     where h.user_id = v_me.user_id and h.kind = 'self' and h.family_member_id is distinct from v_me.id;

    if v_me.role = 'child' then
      -- بقى طفل بعد ما كان عنده صفوف للباقيين: تتشال.
      update public.zad_household_members h
         set archived_at = coalesce(h.archived_at, now()), display_name = 'فرد سابق', birth_year = null, family_member_id = null
       where h.user_id = v_me.user_id and h.synced_from_family and h.family_member_id is not null;
      continue;
    end if;

    for v_other in
      select m.id, m.user_id, m.role, m.member_kind, m.alias, m.birth_year from public.family_members m
       where m.family_id = p_family and m.id <> v_me.id
    loop
      -- «طفل» من role بس: member_kind = child صلة قرابة مش سن.
      v_kind := case when v_other.role = 'child' then 'child' when v_other.member_kind = 'elder' then 'elder' else 'adult' end;
      v_name := coalesce(nullif(btrim(left(btrim(v_other.alias), 60)), ''), 'فرد من العيلة');

      -- صف كتبه صاحب الحساب لنفس الشخص: يتربط بس، من غير ما اسمه أو نوعه يتغيروا.
      update public.zad_household_members h set family_member_id = v_other.id
       where h.id = (
               select x.id from public.zad_household_members x
                where x.user_id = v_me.user_id and x.kind <> 'self' and x.family_member_id is null
                  and not x.synced_from_family and x.archived_at is null
                  and x.linked_user_id = v_other.user_id
                order by x.created_at limit 1)
         and not exists (select 1 from public.zad_household_members y
                          where y.user_id = v_me.user_id and y.family_member_id = v_other.id);

      insert into public.zad_household_members (user_id, display_name, kind, birth_year, family_member_id, synced_from_family)
      values (v_me.user_id, v_name, v_kind, v_other.birth_year, v_other.id, true)
      on conflict (user_id, family_member_id) where family_member_id is not null do update
        set display_name = excluded.display_name, kind = excluded.kind, birth_year = excluded.birth_year
        where zad_household_members.synced_from_family;
    end loop;
  end loop;
end;
$fn$;
revoke all on function public.zad_sync_family_persons(uuid) from public, anon, authenticated;
grant execute on function public.zad_sync_family_persons(uuid) to service_role;

create or replace function public.zad_family_persons_changed()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
begin
  begin
    perform public.zad_sync_family_persons(new.family_id);
  exception when others then
    -- الانضمام أو التعديل مايقعش بسبب المزامنة.
    raise warning 'zad_family_persons sync failed for family %: %', new.family_id, sqlerrm;
  end;
  return null;
end;
$fn$;
revoke all on function public.zad_family_persons_changed() from public, anon, authenticated;

create or replace function public.zad_family_persons_left()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
begin
  -- اسمه عند الباقيين، وأسامي الباقيين عنده. صف «أنا» مابيتلمسش (synced_from_family = false).
  update public.zad_household_members h
     set archived_at = coalesce(h.archived_at, now()), display_name = 'فرد سابق', birth_year = null, family_member_id = null
   where h.synced_from_family
     and (h.family_member_id = old.id or (h.user_id = old.user_id and h.family_member_id is not null));
  return old;
end;
$fn$;
revoke all on function public.zad_family_persons_left() from public, anon, authenticated;

drop trigger if exists zad_family_persons_sync on public.family_members;
create trigger zad_family_persons_sync
  after insert or update of alias, role, member_kind, birth_year, user_id, family_id on public.family_members
  for each row execute function public.zad_family_persons_changed();

drop trigger if exists zad_family_persons_leave on public.family_members;
create trigger zad_family_persons_leave
  before delete on public.family_members
  for each row execute function public.zad_family_persons_left();

-- ملء الموجود مرة واحدة.
do $$
declare r record;
begin
  for r in select distinct family_id from public.family_members where family_id is not null loop
    perform public.zad_sync_family_persons(r.family_id);
  end loop;
end $$;
