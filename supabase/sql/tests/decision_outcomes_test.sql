-- 3.10: zad_crowd_decision_outcomes (migration 20261232150000): 3-home floor, opt-out, family = one home, closed to clients.
-- Needs the crowd_exclusions chain (zad_crowd_allowed, zad_crowd_optouts, zad_is_minor_user), family_members,
-- and 20261004140000_decision_log.sql, on a scratch database.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.u(n int) returns uuid language sql as
  $$ select ('00000000-0000-0000-0000-0000000000d' || n)::uuid $$;
insert into auth.users select pg_temp.u(n) from generate_series(1, 5) n;
insert into public.zad_users (id, currency, country) select pg_temp.u(n), 'SAR', 'SA' from generate_series(1, 5) n;
insert into public.zad_decision_log (user_id, label, one_time_cost, kind, result)
select pg_temp.u(n), 'دهب', 1000 * n, 'gold', 'gained' from generate_series(1, 2) n;
\set QUIET 0

select pg_temp.check((select count(*) from public.zad_crowd_decision_outcomes('gold')) = 0, 'two homes: nothing returned');
insert into public.zad_decision_log (user_id, label, one_time_cost, kind, result) values (pg_temp.u(3), 'دهب', 500, 'gold', 'lost');
select pg_temp.check((select homes from public.zad_crowd_decision_outcomes('gold')) = 3, 'three homes: returned');
select pg_temp.check((select gained from public.zad_crowd_decision_outcomes('gold')) = 2, 'outcome share counted');
select pg_temp.check((select count(*) from public.zad_crowd_decision_outcomes('invest')) = 0, 'other kind: nothing');
insert into public.zad_crowd_optouts (user_id) values (pg_temp.u(3));
select pg_temp.check((select count(*) from public.zad_crowd_decision_outcomes('gold')) = 0, 'opt-out drops below the floor');
delete from public.zad_crowd_optouts;
insert into public.family_groups (id) values ('00000000-0000-0000-0000-00000000fd01') on conflict do nothing;
insert into public.family_members (family_id, user_id, role) values
  ('00000000-0000-0000-0000-00000000fd01', pg_temp.u(2), 'member'), ('00000000-0000-0000-0000-00000000fd01', pg_temp.u(3), 'member');
select pg_temp.check((select count(*) from public.zad_crowd_decision_outcomes('gold')) = 0, 'a family is one home');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_crowd_decision_outcomes(text)', 'execute'), 'clients cannot call it');
