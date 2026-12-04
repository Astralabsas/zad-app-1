-- P3.5 (migration 20261129080000): توقع «شهر» و«فلوس جانبية» بنطاق وقفل تلقائي، على scratch database.
-- الأنواع القديمة (أسبوع، هيخلص) محمية بتستات الدفتر نفسها (forecasts_test / forecast_runs_out_test / forecast_ranges_test)
-- اللي بتتشغّل في الـCI قبل الميجريشن دي وبعدها على نفس الاسيرشنز.
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/forecasts_scaffold.sql
--   psql < supabase/sql/tests/forecast_runs_out_scaffold.sql
--   psql < supabase/sql/tests/forecast_kinds_scaffold.sql
--   psql < supabase/migrations/20261026214500_forecast_ledger.sql
--   psql < supabase/migrations/20261026233000_forecast_runs_out.sql
--   psql < supabase/migrations/20261128240000_forecast_ranges.sql
--   psql < supabase/migrations/20261129080000_forecast_month_side_money.sql
--   psql < supabase/sql/tests/forecast_kinds_test.sql

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
\set b1 '''00000000-0000-0000-0000-0000000000b1'''
\set b2 '''00000000-0000-0000-0000-0000000000b2'''
\set b3 '''00000000-0000-0000-0000-0000000000b3'''
insert into auth.users values (:b1), (:b2), (:b3);

-- مصاريف: ١٢ × ٣٠٠ كل ٧ أيام من ٥/٨ لـ٢١/١٠ (b1, b2). فوقيهم مصروف قديم (برا ٩٠ يوم) ودخل (مش مصروف). b3: ٩ مصاريف بس.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at)
select u, 300, true, 'expense', '2026-08-05 10:00Z'::timestamptz + (i * 7 || ' days')::interval
  from (values (:b1::uuid), (:b2::uuid)) v(u), generate_series(0, 11) i;
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at)
select :b3, 300, true, 'expense', '2026-08-05 10:00Z'::timestamptz + (i * 7 || ' days')::interval from generate_series(0, 8) i;
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at) values
  (:b1, 5000, true, 'expense', '2026-07-01 10:00Z'),
  (:b1, 9999, false, 'income', '2026-09-01 10:00Z');
-- دخل: b1 جانبي (false) ٢٠٠+٣٠٠+٤٠٠ = ٩٠٠ ⇒ ٣٠٠ في الشهر؛ ودخل للميزانية (true) وماتسألش (null) مايتعدوش جانبي. b2 جانبي واحد بس.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, counts_toward_budget, created_at) values
  (:b1, 200, false, 'income', false, '2026-09-01 10:00Z'),
  (:b1, 300, false, 'income', false, '2026-10-01 10:00Z'),
  (:b1, 400, false, 'income', false, '2026-10-15 10:00Z'),
  (:b1, 5000, false, 'income', true, '2026-10-02 10:00Z'),
  (:b1, 7000, false, 'income', null, '2026-10-03 10:00Z'),
  (:b2, 500, false, 'income', false, '2026-10-10 10:00Z');
-- تاريخ مقفول: b1 ٥ شهور بدليل (شهر ١٠٠٠..١٤٠٠، جانبي ٢٠٠..٤٠٠)، b2 شهرين بس.
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select :b1, 'month_spend', '2026-03-01'::timestamptz + (i || ' months')::interval, '2026-03-31'::timestamptz + (i || ' months')::interval,
       1200, 1000 + 100 * i, 8, '2026-03-31'::timestamptz + (i || ' months')::interval from generate_series(0, 4) i;
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select :b1, 'side_money', '2026-03-01'::timestamptz + (i || ' months')::interval, '2026-03-31'::timestamptz + (i || ' months')::interval,
       300, 200 + 50 * i, 2, '2026-03-31'::timestamptz + (i || ' months')::interval from generate_series(0, 4) i;
insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, recorded, settled_at)
select :b2, 'month_spend', '2026-03-01'::timestamptz + (i || ' months')::interval, '2026-03-31'::timestamptz + (i || ' months')::interval,
       1200, 1000, 8, '2026-03-31'::timestamptz + (i || ' months')::interval from generate_series(0, 1) i;
\set QUIET 0

-- ── الفتح ──
select pg_temp.check(public.zad_forecasts_tick('2026-11-01 00:00Z') @> '{"made_month": 2, "made_side_money": 1, "made": 0, "made_runs_out": 0}',
  'month opens for b1+b2 (b3 has 9 expenses < 10), side money only for b1 (b2 has one side income), weekly/run-outs untouched');
select pg_temp.check((select predicted = 1200 from public.zad_forecasts where user_id = :b1 and kind = 'month_spend' and settled_at is null),
  'month predicted = 12 x 300 over 90 days / 3 = 1200 (the July expense and the income are not counted)');
select pg_temp.check((select (low, high) = (1080::numeric, 1320::numeric) from public.zad_forecasts where user_id = :b1 and kind = 'month_spend' and settled_at is null),
  'month range = p20..p80 of 5 evidence months (1080..1320)');
select pg_temp.check((select range_basis like 'p20-p80 of 5%' from public.zad_forecasts where user_id = :b1 and kind = 'month_spend' and settled_at is null), 'month range has its basis');
select pg_temp.check((select low is null and high is null and range_basis is null from public.zad_forecasts where user_id = :b2 and kind = 'month_spend' and settled_at is null),
  'fewer than 3 evidence months = no invented range');
select pg_temp.check((select predicted = 300 from public.zad_forecasts where user_id = :b1 and kind = 'side_money' and settled_at is null),
  'side money predicted = 900 of not-for-budget income / 3 = 300 (budget income and unasked income are not side money)');
select pg_temp.check((select (low, high) = (240::numeric, 360::numeric) from public.zad_forecasts where user_id = :b1 and kind = 'side_money' and settled_at is null),
  'side money range = p20..p80 of 5 evidence months (240..360)');
select pg_temp.check((select count(*) = 0 from public.zad_forecasts where user_id = :b3), 'a home with too little history gets no forecast');
select pg_temp.check((select count(*) = 0 from public.zad_forecasts where kind in ('month_spend', 'side_money') and settled_at is null and in_range is not null), 'open forecasts have no in_range yet');
select pg_temp.check(public.zad_forecasts_tick('2026-11-02 00:00Z') @> '{"made_month": 0, "made_side_money": 0}', 'one open forecast per home and kind: the next day opens nothing');

-- ── القفل التلقائي ──
-- b1 شهر: ٨ مصاريف × ١٥٠ = ١٢٠٠ جوه النطاق. جانبي: ٥٠٠ برا ٢٤٠..٣٦٠، ودخل للميزانية في النافذة مايتعدش.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at)
select :b1, 150, true, 'expense', '2026-11-02 10:00Z'::timestamptz + (i * 3 || ' days')::interval from generate_series(0, 7) i;
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, counts_toward_budget, created_at) values
  (:b1, 500, false, 'income', false, '2026-11-10 10:00Z'),
  (:b1, 8000, false, 'income', true, '2026-11-11 10:00Z');
-- b2 شهر: مصروفين بس (< ٥ = من غير دليل)؛ جانبي b2 ماتفتحش.
insert into public.zad_transactions (user_id, amount, is_expense, txn_kind, created_at) values
  (:b2, 100, true, 'expense', '2026-11-05 10:00Z'), (:b2, 100, true, 'expense', '2026-11-06 10:00Z');
select pg_temp.check(public.zad_forecasts_tick('2026-12-05 00:00Z') @> '{"settled_month": 2, "settled_side_money": 1, "settled": 0, "settled_runs_out": 0}',
  'due month and side-money forecasts settle on their own');
select pg_temp.check((select (actual, recorded, in_range) = (1200::numeric, 8, true) from public.zad_forecasts where user_id = :b1 and kind = 'month_spend' and recorded = 8 and settled_at = '2026-12-05 00:00Z'),
  'month actual 1200 (8 expenses) inside 1080..1320 = in_range true');
select pg_temp.check((select (actual, recorded, in_range) = (500::numeric, 1, false) from public.zad_forecasts where user_id = :b1 and kind = 'side_money' and settled_at = '2026-12-05 00:00Z'),
  'side money actual 500 (one not-for-budget income) outside 240..360 = in_range false');
select pg_temp.check((select (actual, recorded) = (200::numeric, 2) and in_range is null from public.zad_forecasts where user_id = :b2 and kind = 'month_spend' and settled_at = '2026-12-05 00:00Z'),
  'a month with 2 expenses and no range is not judged');

-- ── التغطية ──
select pg_temp.check(public.zad_forecast_range_coverage('2026-12-05 00:00Z', 90) -> 'month_spend' @> '{"judged": 1, "covered": 1, "coverage_pct": 100, "nominal_pct": 60, "enough": false}',
  'coverage: month 1 of 1 judged inside, nominal 60, not enough (< 5)');
select pg_temp.check(public.zad_forecast_range_coverage('2026-12-05 00:00Z', 90) -> 'side_money' @> '{"judged": 1, "covered": 0, "coverage_pct": 0, "nominal_pct": 60}',
  'coverage: side money 0 of 1 judged inside');

-- ── قيود ──
do $$ begin
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted)
  values ('00000000-0000-0000-0000-0000000000b3', 'bogus', now(), now() + interval '1 day', 5);
  raise exception 'FAIL: unknown kind accepted';
exception when check_violation then raise notice 'ok: unknown kind refused'; end $$;
do $$ begin
  insert into public.zad_forecasts (user_id, kind, subject, made_at, due_at, predicted)
  values ('00000000-0000-0000-0000-0000000000b3', 'month_spend', 'x', now(), now() + interval '1 day', 5);
  raise exception 'FAIL: a month forecast with a subject accepted';
exception when check_violation then raise notice 'ok: month forecast takes no subject'; end $$;
do $$ begin
  insert into public.zad_forecasts (user_id, kind, made_at, due_at, predicted, actual, settled_at)
  values ('00000000-0000-0000-0000-0000000000b3', 'side_money', now(), now() + interval '1 day', 5, 1, now());
  raise exception 'FAIL: settled side money without recorded accepted';
exception when check_violation then raise notice 'ok: settled side money needs actual and recorded together'; end $$;
