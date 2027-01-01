-- Plan as decision (migration 20261234290000): a day plan is a decision row; money values still work; junk still refused;
-- the owner still reads and deletes it; the crowd count ignores it. Scratch database only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
\set QUIET 1
insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000b1') on conflict do nothing;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
grant execute on function pg_temp.check(boolean, text) to authenticated;
\set QUIET 0

insert into zad_decision_log (user_id, label, kind, one_time_cost, outcome)
values ('00000000-0000-0000-0000-0000000000a1', 'خطة يوم 2026-12-20', 'day_plan', 0, '{"plan_key":"k","options":[]}');
insert into zad_decision_log (user_id, label, kind, result) values ('00000000-0000-0000-0000-0000000000a1', 'p2', 'day_plan', 'done_all');
insert into zad_decision_log (user_id, label, kind, result) values ('00000000-0000-0000-0000-0000000000a1', 'p3', 'day_plan', 'done_part');
insert into zad_decision_log (user_id, label, kind, result) values ('00000000-0000-0000-0000-0000000000a1', 'p4', 'day_plan', 'changed');
insert into zad_decision_log (user_id, label, kind, result) values ('00000000-0000-0000-0000-0000000000a1', 'gold', 'gold', 'gained');
select pg_temp.check((select count(*) from zad_decision_log) = 5, 'day_plan kind and the three plan results go in');

do $$ begin
  begin
    insert into zad_decision_log (user_id, label, kind) values ('00000000-0000-0000-0000-0000000000a1', 'x', 'nonsense');
    raise exception 'FAIL: unknown kind went in';
  exception when check_violation then raise notice 'ok: unknown kind refused';
  end;
  begin
    insert into zad_decision_log (user_id, label, result) values ('00000000-0000-0000-0000-0000000000a1', 'x', 'nonsense');
    raise exception 'FAIL: unknown result went in';
  exception when check_violation then raise notice 'ok: unknown result refused';
  end;
end $$;

-- Crowd counts are per kind: plan rows never reach a money kind, and a plan kind has no homes to count.
select pg_temp.check((select count(*) from public.zad_crowd_decision_outcomes('gold')) = 0, 'one home: no crowd row for gold');
select pg_temp.check((select count(*) from public.zad_crowd_decision_outcomes('day_plan')) = 0, 'day_plan below the floor');

-- The owner reads and deletes their plan row; another account sees none.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
select pg_temp.check((select count(*) from zad_decision_log) = 0, 'another account sees none');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
select pg_temp.check((select count(*) from zad_decision_log where kind = 'day_plan') = 4, 'owner reads plan rows');
delete from zad_decision_log where kind = 'day_plan';
select pg_temp.check((select count(*) from zad_decision_log) = 1, 'owner deletes plan rows');
reset role;
