-- The weekly forecast alert reads zad_budget_state.available, not the cash in hand, on a scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/forecasts_scaffold.sql
--   psql < supabase/sql/tests/forecast_said_scaffold.sql
--   psql < supabase/sql/tests/forecast_available_scaffold.sql
--   psql < supabase/migrations/20261026214500_forecast_ledger.sql
--   psql < supabase/migrations/20261026223500_forecast_accuracy_said.sql
--   psql < supabase/migrations/20261234140000_forecast_alert_uses_available.sql
--   psql < supabase/sql/tests/forecast_available_test.sql
--
-- Raises on the first failed check; each passing one prints "ok:".

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
-- Every home spends 1200 a week. b1: 300 in hand, 6900 available. b2: a bill of 500 due, already off the 1000 available.
-- b3: bills exceed the money (available below zero). b4: no balance and no limit.
insert into auth.users values ('00000000-0000-0000-0000-0000000000b1'), ('00000000-0000-0000-0000-0000000000b2'),
  ('00000000-0000-0000-0000-0000000000b3'), ('00000000-0000-0000-0000-0000000000b4');
insert into public.zad_users (id, currency)
  select id, 'SAR' from auth.users where id::text like '%b_';
insert into public.user_behavior_profile
  select id, 1200, now() - interval '1 hour' from auth.users where id::text like '%b_';
insert into public.test_balance values
  ('00000000-0000-0000-0000-0000000000b1', 300), ('00000000-0000-0000-0000-0000000000b2', 1500),
  ('00000000-0000-0000-0000-0000000000b3', 300), ('00000000-0000-0000-0000-0000000000b4', 300);
insert into public.test_available values
  ('00000000-0000-0000-0000-0000000000b1', 6900), ('00000000-0000-0000-0000-0000000000b2', 1000),
  ('00000000-0000-0000-0000-0000000000b3', -200);
insert into public.zad_obligations values
  ('00000000-0000-0000-0000-0000000000b2', 500, extract(day from current_date)::int, true, true);
\set QUIET 0

select public._agent_spend_forecast_for_user(id) from auth.users where id::text like '%b_' order by id;
select pg_temp.check((select count(*) from public.agent_tasks where user_id = '00000000-0000-0000-0000-0000000000b1') = 0,
  'no alert when the card says there is enough, whatever the cash in hand');
select pg_temp.check((select task_description like '%المتوقع يخرج 1200.00 SAR والمتاح دلوقتي 1000.00 SAR.%ناقص حوالي 200.00 SAR%'
  from public.agent_tasks where user_id = '00000000-0000-0000-0000-0000000000b2'), 'a bill is not taken off twice');
select pg_temp.check((select task_description like '%والمتاح دلوقتي -200.00 SAR.%ناقص حوالي 1400.00 SAR%'
  from public.agent_tasks where user_id = '00000000-0000-0000-0000-0000000000b3'), 'bills above the money are still a shortage');
select pg_temp.check((select count(*) from public.agent_tasks where user_id = '00000000-0000-0000-0000-0000000000b4') = 0,
  'no alert with no balance and no limit');
