-- رجوع 20261231870000_family_persons. بيتشغّل يدوي بس. مابيلمسش family_members.
-- صف المزامنة اللي حاجة بتشاور عليه (أي مفتاح أجنبي) مابيتمسحش، بيتأرشف: المسح كان هيجرّ بيانات معاه.
drop trigger if exists zad_family_persons_sync on public.family_members;
drop trigger if exists zad_family_persons_leave on public.family_members;
drop function if exists public.zad_family_persons_changed();
drop function if exists public.zad_family_persons_left();
drop function if exists public.zad_sync_family_persons(uuid);

do $$
declare
  fk record;
  v_used text := 'false';
begin
  for fk in
    select c.conrelid::regclass as tbl, a.attname as col
      from pg_constraint c
      join lateral unnest(c.conkey, c.confkey) as k(src, dst) on true
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.src
      join pg_attribute f on f.attrelid = c.confrelid and f.attnum = k.dst
     where c.contype = 'f' and c.confrelid = 'public.zad_household_members'::regclass and f.attname = 'id'
  loop
    v_used := v_used || format(' or exists (select 1 from %s r where r.%I = h.id)', fk.tbl, fk.col);
  end loop;
  execute format('delete from public.zad_household_members h where h.synced_from_family and not (%s)', v_used);
end $$;

update public.zad_household_members set archived_at = coalesce(archived_at, now()) where synced_from_family;

drop index if exists public.zad_household_members_one_per_family_member;
alter table public.zad_household_members drop column if exists family_member_id, drop column if exists synced_from_family;
