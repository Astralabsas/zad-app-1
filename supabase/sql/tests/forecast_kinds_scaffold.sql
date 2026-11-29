-- What 20261129080000_forecast_month_side_money.sql reads from zad_transactions beyond forecasts_scaffold.sql, as live (20260815133417 + txn_kind).
alter table public.zad_transactions add column if not exists txn_kind text check (txn_kind in ('expense', 'income', 'transfer'));
alter table public.zad_transactions add column if not exists counts_toward_budget boolean;
