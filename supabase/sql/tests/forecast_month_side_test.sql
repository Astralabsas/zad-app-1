-- P3.5 (migration 20261129080000): month_spend + side_income, each with a range and auto-settlement, on scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/forecasts_scaffold.sql
--   psql < supabase/sql/tests/forecast_runs_out_scaffold.sql
--   psql < supabase/sql/tests/forecast_month_side_scaffold.sql
--   psql < supabase/migrations/20261026214500_forecast_ledger.sql
--   psql < supabase/migrations/20261026233000_forecast_runs_out.sql
--   psql < supabase/migrations/20261128240000_forecast_ranges.sql
--   psql < supabase/migrations/20261129080000_forecast_month_side_income.sql
--   psql < supabase/sql/tests/forecast_month_side_test.sql

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
\set m1 '''00000000-0000-0000-0000-0000000000b1'''
\set m2 '''00000000-0000-0000-0000-0000000000b2'''
\set m3 '''00000000-0000-0000-0000-0000000000b3'''
\set m4 '''00000000-0000-0000-0000-0000000000b4'''
\set s1 '''00000000-0000-0000-0000-0000000000c1'''
\set s2 '''00000000-0000-0000-0000-0000000000c2'''
\set s3 '''00000000-0000-0000-0000-0000000000c3'''
\set s4 '''00000000-0000-0000-0000-0000000000c4'''
insert into auth.users values (:m1), (:m2), (:m3), (:m4), (:s1), (:s2), (:s3), (:s4);
-- Month users: profile 700/week => October (31 days) predicted 700*31/7 = 3100.
insert into public.user_behavior_profile values (:m1, 700, '2026-10-01 23:00Z'), (:m2, 700, '2026-10-01 23:00Z'),
  (:m3, 700, '2026-10-01 23:00Z'), (:m4, 700, '2026-10-01 23:00Z');
-- m1, m3, m4: 3 evidence months (2800, 3000, 3400 => p20 2880, p80 3240). m2: only 2 => no range.
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select u, 'month_spend', '2026-07-01'::timestamptz + (i || ' months')::interval, '2026-08-01'::timestamptz + (i || ' months')::interval,
       3000, v, 20, '2026-08-01'::timestamptz + (i || ' months')::interval
  from (values ('00000000-0000-0000-0000-0000000000b1'::uuid), ('00000000-0000-0000-0000-0000000000b3'), ('00000000-0000-0000-0000-0000000000b4')) users(u),
       (values (0, 2800), (1, 3000), (2, 3400)) h(i, v);
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select :m2, 'month_spend', '2026-07-01'::timestamptz + (i || ' months')::interval, '2026-08-01'::timestamptz + (i || ' months')::interval,
       3000, v, 20, '2026-08-01'::timestamptz + (i || ' months')::interval
  from (values (0, 2800), (1, 3000)) h(i, v);
-- A thin month (3 expenses) in m2's history must not count as evidence either.
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
values (:m2, 'month_spend', '2026-06-01', '2026-07-01', 3000, 3100, 3, '2026-07-01');

-- Side-income users. Salary = the biggest income of each month; the rest is side income.
-- s1, s2: Aug side 100, Sept side 400 + 400 (salary 9000 each month) => 900 side in 56 days => predicted 900/8 = 112.5.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at)
select u, a, false, 'income', d::timestamptz
  from (values ('00000000-0000-0000-0000-0000000000c1'::uuid), ('00000000-0000-0000-0000-0000000000c2')) users(u),
       (values (9000, '2026-08-25'), (100, '2026-08-15'), (9000, '2026-09-25'), (400, '2026-09-10'), (400, '2026-09-20')) i(a, d);
-- s3: one side income only (not enough to open). s4: salary only.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at) values
  (:s3, 9000, false, 'income', '2026-09-25'), (:s3, 400, false, 'income', '2026-09-10'),
  (:s4, 9000, false, 'income', '2026-08-25'), (:s4, 9000, false, 'income', '2026-09-25');
-- s1: 4 evidence weeks of side income 0,100,200,300 (p20 60, p80 240); s2: only 3 weeks => no range.
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select :s1, 'side_income', '2026-08-01'::timestamptz + (i * 7 || ' days')::interval, '2026-08-08'::timestamptz + (i * 7 || ' days')::interval,
       100, i * 100, 5, '2026-08-08'::timestamptz + (i * 7 || ' days')::interval from generate_series(0, 3) i;
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select :s2, 'side_income', '2026-08-01'::timestamptz + (i * 7 || ' days')::interval, '2026-08-08'::timestamptz + (i * 7 || ' days')::interval,
       100, i * 100, 5, '2026-08-08'::timestamptz + (i * 7 || ' days')::interval from generate_series(0, 2) i;
-- A silent week (0 side income, 1 transaction) in s2's history is not evidence.
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
values (:s2, 'side_income', '2026-07-01', '2026-07-08', 100, 0, 1, '2026-07-08');
\set QUIET 0

select public.zad_forecasts_tick('2026-10-02 00:00Z');

-- ── month_spend at open ──
select pg_temp.check((select (low, high) = (2880::numeric, 3240::numeric) and predicted = 3100 and due_at = '2026-11-01Z'
                        from public.zad_forecasts where user_id = :m1 and kind = 'month_spend' and settled_at is null),
  'month range = p20..p80 of 3 evidence cycles (2880..3240), predicted 3100 for the whole 31-day cycle');
select pg_temp.check((select range_basis like 'p20-p80 of 3 settled cycles%' from public.zad_forecasts where user_id = :m1 and kind = 'month_spend' and settled_at is null), 'month range has its basis');
select pg_temp.check((select low is null and high is null and range_basis is null from public.zad_forecasts where user_id = :m2 and kind = 'month_spend' and settled_at is null),
  'fewer than 3 evidence cycles (a thin one does not count) = no invented range');
select pg_temp.check((select count(*) = 0 from public.zad_forecasts where kind = 'month_spend' and settled_at is null and user_id not in (:m1, :m2, :m3, :m4)), 'no month forecast without a fresh profile');

-- ── side_income at open ──
select pg_temp.check((select (low, high) = (60::numeric, 240::numeric) and predicted = 112.50 from public.zad_forecasts where user_id = :s1 and kind = 'side_income' and settled_at is null),
  'side range = p20..p80 of 4 evidence weeks (60..240), predicted 900/8 = 112.5 (salary excluded)');
select pg_temp.check((select low is null and high is null from public.zad_forecasts where user_id = :s2 and kind = 'side_income' and settled_at is null),
  'fewer than 4 evidence weeks (a silent week does not count) = no range');
select pg_temp.check((select count(*) = 0 from public.zad_forecasts where kind = 'side_income' and settled_at is null and user_id in (:s3, :s4)),
  'one side income or salary only = no side forecast at all');

-- ── auto-settle: side income ──
-- s1 week Oct 2-9: salary 10000 on Oct 1 (outside the week), side 150 on Oct 4, plus 2 expenses = 3 transactions (evidence).
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at) values
  (:s1, 10000, false, 'income', '2026-10-01 09:00Z'), (:s1, 150, false, 'income', '2026-10-04 10:00Z'),
  (:s1, 50, true, 'expense', '2026-10-05 10:00Z'), (:s1, 60, true, 'expense', '2026-10-06 10:00Z');
select pg_temp.check(public.zad_forecasts_tick('2026-10-09 00:00Z') ->> 'settled_side' = '2', 's1 and s2 weeks settle on their own');
select pg_temp.check((select actual = 150 and recorded = 3 and in_range from public.zad_forecasts where user_id = :s1 and kind = 'side_income' and settled_at = '2026-10-09 00:00Z'),
  's1 side income 150 (salary excluded) inside 60..240 = in_range true');
-- Second week: side 1000 (outside) + 3 transactions.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at) values
  (:s1, 1000, false, 'income', '2026-10-12 10:00Z'), (:s1, 50, true, 'expense', '2026-10-13 10:00Z'), (:s1, 60, true, 'expense', '2026-10-14 10:00Z');
select public.zad_forecasts_tick('2026-10-16 00:00Z');
select pg_temp.check((select actual = 1000 and in_range = false from public.zad_forecasts where user_id = :s1 and kind = 'side_income' and settled_at = '2026-10-16 00:00Z'),
  's1 side income 1000 outside the range = in_range false');
-- Third week: no transactions at all = not evidence.
select public.zad_forecasts_tick('2026-10-23 00:00Z');
select pg_temp.check((select actual = 0 and recorded = 0 and in_range is null from public.zad_forecasts where user_id = :s1 and kind = 'side_income' and settled_at = '2026-10-23 00:00Z'),
  'a silent week (no transactions at all) is not judged');

-- ── auto-settle: month ──
-- m1: 10 expenses = 3000 (inside the range); the first is on Oct 1, before the forecast was made, so it must count from the cycle start.
insert into public.zad_transactions (user_id, amount, is_expense, created_at)
select :m1, 300, true, '2026-10-01 10:00Z'::timestamptz + (i || ' days')::interval from generate_series(0, 9) i;
-- m3: 10 expenses = 5000 (outside). m4: only 3 expenses (not evidence).
insert into public.zad_transactions (user_id, amount, is_expense, created_at)
select :m3, 500, true, '2026-10-03 10:00Z'::timestamptz + (i || ' days')::interval from generate_series(0, 9) i;
insert into public.zad_transactions (user_id, amount, is_expense, created_at) values
  (:m4, 1000, true, '2026-10-05 10:00Z'), (:m4, 1000, true, '2026-10-06 10:00Z'), (:m4, 1000, true, '2026-10-07 10:00Z');
select pg_temp.check(public.zad_forecasts_tick('2026-10-24 00:00Z') ->> 'settled_month' = '0', 'a cycle that has not ended is not settled');
select pg_temp.check(public.zad_forecasts_tick('2026-11-01 01:00Z') ->> 'settled_month' = '4', 'all four month forecasts settle when the cycle ends');
select pg_temp.check((select actual = 3000 and recorded = 10 and in_range from public.zad_forecasts where user_id = :m1 and kind = 'month_spend' and made_at = '2026-10-02 00:00Z'),
  'm1 actual 3000 (from the cycle start) inside 2880..3240 = in_range true');
select pg_temp.check((select actual = 5000 and in_range = false from public.zad_forecasts where user_id = :m3 and kind = 'month_spend' and made_at = '2026-10-02 00:00Z'),
  'm3 actual 5000 outside the range = in_range false');
select pg_temp.check((select actual = 3000 and recorded = 3 and in_range is null from public.zad_forecasts where user_id = :m4 and kind = 'month_spend' and made_at = '2026-10-02 00:00Z'),
  'm4 only 3 expenses = not judged');
select pg_temp.check((select in_range is null from public.zad_forecasts where user_id = :m2 and kind = 'month_spend' and made_at = '2026-10-02 00:00Z'), 'no range = no verdict');

-- ── coverage ──
select pg_temp.check(public.zad_forecast_range_coverage('2026-11-02 00:00Z', 90) -> 'month_spend' @> '{"judged": 2, "covered": 1, "coverage_pct": 50, "nominal_pct": 60, "enough": false}',
  'month coverage: 1 of 2 judged cycles inside, nominal 60, not enough (< 5)');
select pg_temp.check(public.zad_forecast_range_coverage('2026-11-02 00:00Z', 90) -> 'side_income' @> '{"judged": 2, "covered": 1, "coverage_pct": 50, "nominal_pct": 60, "enough": false}',
  'side coverage: 1 of 2 judged weeks inside, nominal 60, not enough (< 5)');

-- ── constraints ──
do $$ begin
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted)
  values ('00000000-0000-0000-0000-0000000000b1', 'bogus_kind', now(), now() + interval '1 day', 5);
  raise exception 'FAIL: unknown kind accepted';
exception when check_violation then raise notice 'ok: unknown kind refused'; end $$;
