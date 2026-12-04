-- E50 part 1: owner-only RLS, no direct writes, off by default, no default thresholds, named sharing, purge by cascade.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create function pg_temp.overview(x text, owner text) returns boolean language plpgsql as $$
begin perform pg_temp.as_user(x); return (public.zad_glucose_overview(pg_temp.u(owner)) ->> 'allowed')::boolean; end $$;

-- a1 patient, a2 chosen relative, a3 other relative, a4 child, b1 stranger.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','b1']) x;
insert into public.zad_users (id) select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','b1']) x;
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role, member_kind)
select 'f0000000-0000-0000-0000-000000000001', pg_temp.u(x), r, k
  from (values ('a1','admin',null), ('a2','member','spouse'), ('a3','member',null), ('a4','child','child')) v(x, r, k);

insert into public.zad_glucose_settings (user_id) values (pg_temp.u('a1'));
select pg_temp.check((select not enabled and high_limit is null and low_limit is null and unit is null
                        from public.zad_glucose_settings), 'off by default and no default thresholds');
insert into public.zad_glucose_readings (id, user_id, value, unit, measured_at)
  values (gen_random_uuid(), pg_temp.u('a1'), 120, 'mg_dl', now());

-- RLS: owner only, even for the chosen viewer (viewers read through the function).
insert into public.zad_glucose_viewers (user_id, viewer_id) values (pg_temp.u('a1'), pg_temp.u('a2'));
set role authenticated;
select pg_temp.as_user('a1');
select pg_temp.check((select count(*) from public.zad_glucose_readings) = 1, 'owner reads own rows');
select pg_temp.as_user('a2');
select pg_temp.check((select count(*) from public.zad_glucose_readings) = 0, 'viewer cannot read the table');
select pg_temp.as_user('a3');
select pg_temp.check((select count(*) from public.zad_glucose_settings) = 0, 'family cannot read settings');
do $$ begin
  insert into public.zad_glucose_readings (id, user_id, value, unit, measured_at)
  values (gen_random_uuid(), 'a0000000-0000-0000-0000-0000000000a3', 100, 'mg_dl', now());
  raise exception 'FAILED: direct insert allowed';
exception when insufficient_privilege then null; end $$;
reset role;

select pg_temp.check(pg_temp.overview('a1', 'a1'), 'owner sees');
select pg_temp.check(pg_temp.overview('a2', 'a1'), 'named viewer sees');
select pg_temp.check(not pg_temp.overview('a3', 'a1'), 'unnamed relative does not see');
select pg_temp.check(not pg_temp.overview('b1', 'a1'), 'stranger does not see');
delete from public.zad_glucose_viewers;
select pg_temp.check(not pg_temp.overview('a2', 'a1'), 'revoked at once');

-- Leaving the family deletes the share.
insert into public.zad_glucose_viewers (user_id, viewer_id) values (pg_temp.u('a1'), pg_temp.u('a2'));
delete from public.family_members where user_id = pg_temp.u('a2');
select pg_temp.check(not exists (select 1 from public.zad_glucose_viewers), 'leaving removes the share');

-- Purge: everything goes with the account.
insert into public.zad_insulin_regimens (id, user_id, insulin_kind, name) values (gen_random_uuid(), pg_temp.u('a1'), 'long', 'x');
insert into public.zad_insulin_doses (id, user_id, insulin_kind, units, taken_at) values (gen_random_uuid(), pg_temp.u('a1'), 'long', 1, now());
insert into public.zad_glucose_meals (id, user_id, eaten_at) values (gen_random_uuid(), pg_temp.u('a1'), now());
insert into public.zad_health_context (user_id, condition) values (pg_temp.u('a1'), 'diabetes');
delete from public.zad_users where id = pg_temp.u('a1');
delete from auth.users where id = pg_temp.u('a1');
select pg_temp.check(
  (select count(*) from public.zad_glucose_settings) + (select count(*) from public.zad_glucose_readings)
  + (select count(*) from public.zad_insulin_regimens) + (select count(*) from public.zad_insulin_doses)
  + (select count(*) from public.zad_glucose_meals) + (select count(*) from public.zad_health_context) = 0, 'purged by cascade');
