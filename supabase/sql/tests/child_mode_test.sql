-- M1.10: the explicit Child Mode flag (20261233280000). Scratch database only:
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20260921130000_family_membership_through_the_server.sql   (guards + zad_is_family_admin)
--   psql < supabase/sql/tests/child_mode_test.sql        (adds the few extra columns/tables, then the migration, then checks)
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
alter table public.family_members add column if not exists member_kind text, add column if not exists birth_year integer;
create table if not exists public.zad_household_members (id uuid primary key default gen_random_uuid(), linked_user_id uuid, kind text, archived_at timestamptz);
\i supabase/migrations/20261233280000_child_mode_flag.sql
insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000b1'),
  ('00000000-0000-0000-0000-0000000000c1'), ('00000000-0000-0000-0000-0000000000d1') on conflict do nothing;
insert into public.family_groups (id, invite_code) values ('00000000-0000-0000-0000-00000000f001', 'F') on conflict do nothing;
insert into public.family_members (id, family_id, user_id, role, birth_year, member_kind) values
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000a1', 'admin', 1985, null),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000b1', 'member', null, null),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000c1', 'member', extract(year from now())::int - 15, null),
  ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000d1', 'child', null, null),
  ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000e1', 'member', null, 'teen'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000f1', 'member', extract(year from now())::int - 20, null);
create or replace function pg_temp.who(p text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', case p
    when 'A' then '00000000-0000-0000-0000-0000000000a1' when 'B' then '00000000-0000-0000-0000-0000000000b1'
    when 'C' then '00000000-0000-0000-0000-0000000000c1' end, 'role', 'authenticated')::text, false);
end $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
grant execute on function pg_temp.who(text) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
\set QUIET 0

-- Only an explicit parent action makes a child: role child (set by an admin) yes; teen kind or age 15 alone no.
select pg_temp.check((select child_mode from family_members where user_id = '00000000-0000-0000-0000-0000000000d1'), 'role child starts in child mode');
select pg_temp.check(not (select child_mode from family_members where user_id = '00000000-0000-0000-0000-0000000000c1'), 'age 15 without the flag is an adult');
select pg_temp.check(not (select child_mode from family_members where user_id = '00000000-0000-0000-0000-0000000000e1'), 'a teen without the flag is an adult');
select pg_temp.check(not (select child_mode from family_members where user_id = '00000000-0000-0000-0000-0000000000a1'), 'an adult does not');

set role authenticated;
select pg_temp.who('A');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000b2', true)) ->> 'ok' = 'true',
  'the admin turns it on for an unknown-age member');
select pg_temp.check((select child_mode from family_members where id = '00000000-0000-0000-0000-0000000000b2'), 'and that member is a minor');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000f2', true)) ->> 'reason' = 'needs_consent',
  'a known 20-year-old needs their own consent');
select pg_temp.check(not (select child_mode from family_members where id = '00000000-0000-0000-0000-0000000000f2'), 'and the flag did not move');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000a2', true)) ->> 'ok' = 'true',
  'the member themself can opt in');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000a2', false)) ->> 'ok' = 'true', 'and back out');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000d2', false)) ->> 'ok' = 'true', 'the admin turns a child off');
select pg_temp.check((select role from family_members where id = '00000000-0000-0000-0000-0000000000d2') = 'member', 'which also drops the role child');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000d2', true)) ->> 'ok' = 'true', 'and on again: unknown age is the admin''s call');

-- A direct write to the flag is refused, even by the admin.
do $$ begin
  update family_members set child_mode = true where id = '00000000-0000-0000-0000-0000000000b2';
  raise exception 'FAIL: wrote child_mode directly';
exception when insufficient_privilege then raise notice 'ok: the flag is written only through the RPC'; end $$;

-- A non-admin cannot flip anyone.
select pg_temp.who('B');
select pg_temp.check((select zad_set_child_mode('00000000-0000-0000-0000-0000000000c2', false)) ->> 'reason' = 'not_an_admin', 'a non-admin cannot turn a child off');

-- Role set to child by an admin still switches the mode on.
select pg_temp.who('A');
update family_members set role = 'child' where id = '00000000-0000-0000-0000-0000000000c2';
select pg_temp.check((select child_mode from family_members where id = '00000000-0000-0000-0000-0000000000c2'), 'setting role child keeps the flag in step');
reset role;
select pg_temp.check(zad_is_minor_user('00000000-0000-0000-0000-0000000000b1'), 'zad_is_minor_user reads the flag');
select pg_temp.check(zad_is_minor_user('00000000-0000-0000-0000-0000000000d1'), 'and a child turned back on is a minor again');
select pg_temp.check(not zad_is_minor_user('00000000-0000-0000-0000-0000000000e1'), 'a teen without the flag is not a minor');
