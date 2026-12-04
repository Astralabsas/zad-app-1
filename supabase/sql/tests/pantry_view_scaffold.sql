-- On top of scratch_scaffold.sql + view_rpcs_scaffold.sql + visibility_matrix_scaffold.sql: what zad_view_pantry (20261129120000) reads.
-- zad_inventory.unit / restock_mode, zad_consumption, a minimal zad_forecasts, the private schema's canonical-name function
-- (stand-in: identity) and zad_forecast_slack_runs_out (the live body of 20261128240000, which the scratch DB cannot load whole).
-- Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

alter table public.zad_inventory add column if not exists unit text;
alter table public.zad_inventory add column if not exists restock_mode text;
alter table public.zad_inventory add column if not exists created_at timestamptz default now();

create table public.zad_consumption (user_id uuid not null, item_name text not null, avg_daily_qty double precision, sample_count int default 0,
  rate_known boolean not null default false, last_computed_at timestamptz default now(), primary key (user_id, item_name));

create table public.zad_forecasts (id uuid primary key default gen_random_uuid(), user_id uuid not null, kind text not null,
  subject text, predicted numeric, actual numeric, outcome text, settled_at timestamptz default now());

create schema if not exists private;
create or replace function private.zad_product_canonical_for(p_user uuid, p_name text) returns text language sql stable as $$ select p_name $$;

create or replace function public.zad_forecast_slack_runs_out(p_user uuid)
returns table (m numeric, n int)
language sql stable set search_path to 'public' as $fn$
  select case when count(*) >= 5 then round((percentile_cont(0.5) within group (order by abs(actual - predicted)))::numeric, 1) end,
         count(*)::int
    from public.zad_forecasts
   where user_id = p_user and kind = 'runs_out' and outcome = 'out' and actual is not null;
$fn$;
