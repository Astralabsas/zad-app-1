-- What 20261129080000_forecast_month_side_income.sql reads beyond forecasts_scaffold.sql, as live 2026-11-28.
-- zad_budget_period is stubbed as the calendar month in UTC (same column names as the live function, which
-- budget_period_test.sql covers): this test is about the forecast ledger, not how the cycle is computed.
alter table public.zad_transactions add column if not exists txn_kind text;
create or replace function public.zad_budget_period(p_at timestamptz default now(), p_user uuid default null)
returns table (period_start date, period_end date, starts_at timestamptz, ends_at timestamptz, time_zone text,
               cycle_start_day int, cycle_anchor text, is_calendar_month boolean)
language sql stable as $$
  select date_trunc('month', p_at at time zone 'UTC')::date,
         (date_trunc('month', p_at at time zone 'UTC') + interval '1 month')::date,
         (date_trunc('month', p_at at time zone 'UTC') at time zone 'UTC'),
         ((date_trunc('month', p_at at time zone 'UTC') + interval '1 month') at time zone 'UTC'),
         'UTC', null::int, null::text, true
$$;
