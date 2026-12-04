-- Item 48: the household suhoor time goes through the door; the fit answers with names only.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create sequence pg_temp.n;
create function pg_temp.set_time(x text, p_time text) returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_commit_my_intent('suhoor.time_set', 'su:' || nextval('pg_temp.n'), jsonb_build_object('time', p_time));
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.fit(x text, p_fajr time default '04:30') returns jsonb language plpgsql as $$
begin
  perform pg_temp.as_user(x);
  return public.zad_suhoor_fit(current_date + 1, p_fajr);
end $$;

-- a1 admin, a2 sleeps late, a3 has an early appointment, a4 child, b1 no family.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','a4','b1']) x;
insert into public.zad_users (id, country) select pg_temp.u(x), 'EG' from unnest(array['a1','a2','a3','a4','b1']) x;
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role, alias)
select 'f0000000-0000-0000-0000-000000000001', pg_temp.u(x), r, a
  from (values ('a1','admin','Amal'), ('a2','member','Badr'), ('a3','member','Dina'), ('a4','child','Tala')) v(x, r, a);
update public.zad_users set sleep_bed = '23:00' where id = pg_temp.u('a1');
update public.zad_users set sleep_bed = '01:00' where id = pg_temp.u('a2');
insert into public.zad_appointments (user_id, starts_at)
values (pg_temp.u('a3'), (current_date + 1 + time '02:30') at time zone 'Africa/Cairo');

select pg_temp.check(pg_temp.set_time('a4', '03:30') = 'not_allowed', 'child cannot set');
select pg_temp.check(pg_temp.set_time('b1', '03:30') = 'not_in_family', 'no family');
select pg_temp.check(pg_temp.set_time('a1', '15:00') = 'bad_time', 'afternoon refused');
select pg_temp.check(pg_temp.set_time('a2', '03:15') = 'ok', 'any adult sets');
select pg_temp.check((select suhoor_time from public.family_suhoor) = time '03:15', 'saved');

-- Fajr 04:30: candidates 03:00..04:00. a2 (bed 01:00) is unsuited before 04:00; a3 (02:30 appointment) up to 03:15.
select pg_temp.check(pg_temp.fit('a1') ->> 'suggested' = '04:00', 'suggests the time that suits all');
select pg_temp.check((pg_temp.fit('a1') -> 'options' -> 0) = '{"time":"03:00","not_suited":["Badr","Dina"]}'::jsonb, 'names only');
select pg_temp.check((pg_temp.fit('a1') ->> 'unknown')::int = 2, 'members without a window are counted');
select pg_temp.check(pg_temp.fit('a1')::text not like '%01:00%' and pg_temp.fit('a1')::text not like '%02:30%', 'no schedule leaks');
select pg_temp.check(pg_temp.fit('a4') ->> 'reason' = 'not_allowed', 'child gets nothing');
select pg_temp.check(pg_temp.fit('b1') ->> 'reason' = 'not_allowed', 'outsider gets nothing');
select pg_temp.check(pg_temp.fit('a1', '04:07') ->> 'reason' = 'bad_time', 'quarters only');
select pg_temp.check(pg_temp.set_time('a1', null) = 'ok', 'clear');
select pg_temp.check(not exists (select 1 from public.family_suhoor), 'cleared');
