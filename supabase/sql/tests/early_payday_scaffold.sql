-- On top of the budget_reads chain: what 20261233090000 touches beyond it. Scratch only.
\set ON_ERROR_STOP on
-- Same answer as production for EG: view_rpcs_scaffold says UTC, which is a different day from 22:00 to 24:00 UTC.
create or replace function public.zad_market_timezone(p text) returns text language sql immutable as $$ select 'Africa/Cairo'::text $$;
create or replace function public.zad_account_timezone(p_user uuid) returns text language sql stable as $$ select 'Africa/Cairo'::text $$;
create table if not exists public.zad_voice_moments (id uuid primary key default gen_random_uuid(), user_id uuid, moment text, facts jsonb,
  created_at timestamptz default now());
create table if not exists public.telegram_pending_writes (id uuid primary key default gen_random_uuid(), expires_at timestamptz not null default now() + interval '30 minutes');
create table if not exists public.telegram_pending_pharmacy (id uuid primary key default gen_random_uuid(), expires_at timestamptz not null default now() + interval '30 minutes');
create table if not exists public.agent_tasks (id uuid primary key default gen_random_uuid(), user_id uuid, kind text, task_description text,
  scheduled_for timestamptz, created_at timestamptz default now());
alter table public.agent_tasks add column if not exists kind text, add column if not exists task_description text,
  add column if not exists scheduled_for timestamptz, add column if not exists created_at timestamptz default now();
create table if not exists public.zad_product_events (id uuid primary key default gen_random_uuid(), user_id uuid, name text);
drop trigger if exists zad_bank_off_tells on public.zad_product_events;
create or replace function public.zad_money_decimals(p_currency text) returns int language sql immutable as $$ select 2 $$;
create or replace function public.zad_round_money(p_user uuid, p numeric) returns numeric language sql stable as $$ select round(p, 2) $$;
