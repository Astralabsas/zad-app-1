-- وضع الأطفال: جدول المدرسة + zad_view_kid_home (20261129140000), on a scratch database:
--   scratch_scaffold, 20261129140000, then this file.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
create or replace function pg_temp.try(q text) returns text language plpgsql as $$
begin execute q; return ''; exception when others then return sqlerrm; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
grant execute on function pg_temp.try(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set k2 '''00000000-0000-0000-0000-0000000000d2'''
\set o '''00000000-0000-0000-0000-0000000000b1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''
\set fma '''00000000-0000-0000-0000-00000000ee00'''
\set fmk '''00000000-0000-0000-0000-00000000ee01'''
\set fmk2 '''00000000-0000-0000-0000-00000000ee02'''
\set fmo '''00000000-0000-0000-0000-00000000ee03'''

insert into auth.users values (:a), (:k), (:k2), (:o);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (id, family_id, user_id, role, alias) values
  (:fma, :fam, :a, 'admin', 'الأب'), (:fmk, :fam, :k, 'child', 'سلمى'), (:fmk2, :fam, :k2, 'child', 'عمر'),
  (:fmo, :fam2, :o, 'admin', 'جار');
insert into public.family_chores (family_id, assigned_to, title) values
  (:fam, :fmk, 'ذاكري'), (:fam, :fmk2, 'رتّب الأوضة');
grant select on public.family_chores to authenticated;
\set QUIET 0

-- ── الأب يكتب الجدول ──
-- خانة «رياضيات» دايماً في يوم غير النهارده (الاتنين كان بيخليها تقع على نفس يوم خانة «عربي» فـ«النهارده» تبقى ٢).
select pg_temp.who(:a);
select pg_temp.check((public.zad_set_school_slot(:fmk, (extract(isodow from (now() at time zone 'Africa/Cairo'))::int % 7) + 1, '08:00', '08:45', 'رياضيات', 'قاعة ٣') ->> 'ok')::boolean, 'a guardian adds a slot');
select public.zad_set_school_slot(:fmk, extract(isodow from (now() at time zone 'Africa/Cairo'))::int, '09:00', '09:45', 'عربي');
select public.zad_set_school_slot(:fmk2, 2, '08:00', '08:45', 'علوم');
select pg_temp.check(pg_temp.try($q$select public.zad_set_school_slot('00000000-0000-0000-0000-00000000ee01', 9, '08:00', '08:45', 'x')$q$) like '%invalid_slot%', 'bad weekday refused');
select pg_temp.check(pg_temp.try($q$select public.zad_set_school_slot('00000000-0000-0000-0000-00000000ee01', 1, '09:00', '08:00', 'x')$q$) like '%invalid_slot%', 'end before start refused');
select pg_temp.check(pg_temp.try($q$select public.zad_set_school_slot('00000000-0000-0000-0000-00000000ee00', 1, '08:00', '08:45', 'x')$q$) like '%not_your_child%', 'cannot set a slot for an adult');
select pg_temp.check((public.zad_view_kid_home(:fmk) -> 'timetable_week')::text like '%رياضيات%', 'guardian reads the child week');
select pg_temp.check(jsonb_array_length(public.zad_view_kid_home(:fmk) -> 'timetable_today') = 1, 'today holds only today''s slot');

-- ── الطفل ──
select pg_temp.who(:k);
select pg_temp.check(jsonb_array_length(public.zad_view_kid_home() -> 'chores') = 1, 'child sees only own chores');
select pg_temp.check((public.zad_view_kid_home() -> 'chores')::text like '%ذاكري%', 'the own chore is the right one');
select pg_temp.check(jsonb_array_length(public.zad_view_kid_home() -> 'timetable_week') = 2, 'child sees own timetable');
select pg_temp.check(pg_temp.try(format('select public.zad_view_kid_home(%L)', '00000000-0000-0000-0000-00000000ee02')) like '%not_allowed%', 'child cannot read a sibling');
select pg_temp.check(pg_temp.try($q$select public.zad_set_school_slot('00000000-0000-0000-0000-00000000ee01', 1, '08:00', '08:45', 'x')$q$) like '%not_your_child%', 'child cannot write a slot');
select pg_temp.check(pg_temp.try($q$insert into public.family_school_timetable (family_id, member_id, weekday, starts_at, ends_at, subject) values ('00000000-0000-0000-0000-0000000000f1','00000000-0000-0000-0000-00000000ee01',1,'10:00','10:45','x')$q$) like '%permission denied%', 'no direct insert');
select pg_temp.check((select count(*) from public.family_school_timetable) = 2, 'RLS: table read shows only own slots');
select pg_temp.check(pg_temp.try($q$select public.zad_delete_school_slot((select id from public.family_school_timetable limit 1))$q$) like '%slot_not_found%', 'child cannot delete');

-- ── عيلة تانية ──
select pg_temp.who(:o);
select pg_temp.check(pg_temp.try(format('select public.zad_view_kid_home(%L)', '00000000-0000-0000-0000-00000000ee01')) like '%not_allowed%', 'another family admin cannot read the child');
select pg_temp.check((select count(*) from public.family_school_timetable) = 0, 'another family sees no slots');

-- ── الأب يمسح ──
select pg_temp.who(:a);
select pg_temp.check((public.zad_delete_school_slot((select id from public.family_school_timetable where subject = 'رياضيات')) ->> 'ok')::boolean, 'guardian deletes a slot');
select pg_temp.check(jsonb_array_length(public.zad_view_kid_home(:fmk) -> 'timetable_week') = 1, 'the slot is gone');
