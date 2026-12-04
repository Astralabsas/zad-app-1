-- On top of scratch + view_rpcs + visibility_matrix + user_budget_split scaffolds: the extra live shape that the P2.5b
-- invoker readers (20261129070000) touch. Scratch only. Date arithmetic helpers (next due / renewal / cash balance) are
-- stubbed: this test is about WHERE the budget columns are read from, not about how the dates are computed.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
alter table public.zad_users add column if not exists currency text;
alter table public.zad_transactions
  add column if not exists counts_toward_budget boolean, add column if not exists is_verified boolean default false,
  add column if not exists transfer_to text, add column if not exists merchant text, add column if not exists note text, add column if not exists title text;
alter table public.zad_obligations
  add column if not exists title text, add column if not exists active boolean default true, add column if not exists confirmed boolean default true,
  add column if not exists recurrence text, add column if not exists kind text,
  add column if not exists due_day int, add column if not exists due_date date, add column if not exists category text,
  add column if not exists status text default 'active';
alter table public.zad_subscriptions
  add column if not exists name text, add column if not exists title text, add column if not exists kind text, add column if not exists renewal_date text, add column if not exists due_day int,
  add column if not exists billing_cycle text, add column if not exists is_confirmed boolean default true,
  add column if not exists status text default 'active';
alter table public.zad_appointments
  add column if not exists expected_cost numeric, add column if not exists is_confirmed boolean default true;
create table if not exists public.zad_insights (id uuid primary key default gen_random_uuid(), user_id uuid not null, dedupe_key text, about_item text,
  created_at timestamptz default now());
create or replace function public.zad_obligation_next_due(p_recurrence text, p_due_day int, p_due_date date, p_asof date)
  returns date language sql immutable as $$ select null::date $$;
create or replace function public.zad_subscription_next_renewal(p_renewal_date text, p_due_day int, p_billing_cycle text, p_asof date)
  returns date language sql immutable as $$ select null::date $$;
create or replace function public.zad_cash_balance(p_user uuid) returns numeric language sql stable as $$ select 0::numeric $$;
