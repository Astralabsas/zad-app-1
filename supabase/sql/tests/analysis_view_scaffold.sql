-- On top of scratch_scaffold.sql + view_rpcs_scaffold.sql + visibility_matrix_scaffold.sql: the columns and tables
-- zad_view_analysis reads that they do not carry, shaped as live 2026-12-30. Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

alter table public.zad_users add column if not exists timezone text;
create or replace function public.zad_account_timezone(p_user uuid) returns text language sql stable as $$
  select coalesce((select u.timezone from public.zad_users u where u.id = p_user), 'Africa/Cairo') $$;
alter table public.zad_users add column if not exists test_cycle_start date;
create or replace function public.zad_money_decimals(p_currency text)
returns int language sql immutable as $$
  select case when upper(btrim(coalesce(p_currency, ''))) in ('KWD','BHD','OMR','JOD','TND','IQD','LYD') then 3 else 2 end
$$;
create or replace function public.zad_round_money(p_uid uuid, p_x numeric)
returns numeric language sql stable set search_path = public as $$
  select round(p_x, public.zad_money_decimals((select u.currency from public.zad_users u where u.id = p_uid)))
$$;
revoke all on function public.zad_round_money(uuid, numeric) from public, anon;
grant execute on function public.zad_round_money(uuid, numeric) to authenticated, service_role;
create or replace function public.zad_budget_period(p_at timestamptz default now(), p_user uuid default auth.uid()) returns table (period_start date) language sql stable as $$
  select u.test_cycle_start from public.zad_users u where u.id = p_user and u.test_cycle_start is not null $$;
alter table public.zad_transactions add column if not exists title text not null default '';
alter table public.zad_transactions add column if not exists merchant_name text;
alter table public.zad_transactions add column if not exists counts_toward_budget boolean;
alter table public.zad_pharmacy_doses add column if not exists taken_at timestamptz;
alter table public.zad_pharmacy_items add column if not exists dose_times text;
alter table public.family_chores add column if not exists completed_at timestamptz;

create table if not exists public.zad_purchases (id uuid primary key default gen_random_uuid(), user_id uuid not null, transaction_id uuid, source_type text,
  lines jsonb not null, result jsonb not null default '{}', created_at timestamptz not null default now());
create table if not exists public.zad_waste_log (id uuid primary key default gen_random_uuid(), user_id uuid not null, item_name text not null,
  quantity numeric not null default 1, unit text, logged_at timestamptz not null default now());
create table if not exists public.agent_actions (id uuid primary key default gen_random_uuid(), user_id uuid not null, source text not null default 'app_chat',
  tool_name text not null, input jsonb not null default '{}', target_table text, target_id uuid, status text not null default 'applied',
  result_summary text, created_at timestamptz not null default now(), seq bigint generated always as identity);
do $$ declare t text; begin
  foreach t in array array['zad_purchases', 'zad_waste_log', 'agent_actions'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = 'own_rows') then
      execute format('create policy own_rows on public.%I for select to authenticated using (user_id = (select auth.uid()))', t);
    end if;
  end loop;
end $$;
