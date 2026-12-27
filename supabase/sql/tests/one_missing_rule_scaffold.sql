-- On top of the pantry learning chain (real private.zad_pantry_runout): the rest zad_view_pantry reads. Scratch only.
\set ON_ERROR_STOP on
alter table public.zad_inventory add column if not exists low_stock_threshold numeric;
alter table public.zad_inventory add column if not exists expiry_date text;
create or replace function public.zad_is_minor_user(p_user uuid) returns boolean language sql stable as $$ select false $$;
create or replace function public.zad_view_num(p_value numeric, p_source text) returns jsonb language sql immutable as $$
  select jsonb_build_object('value', p_value, 'source', p_source) $$;
create or replace function public.zad_forecast_slack_runs_out(p_user uuid) returns table (m numeric, n int) language sql stable as $$
  select null::numeric, 0 $$;
