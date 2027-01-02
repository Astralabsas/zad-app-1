-- On top of the early_payday chain: what 20261234360000 needs to be created and to log one payment. Scratch only.
\set ON_ERROR_STOP on
create table if not exists public.zad_category_budgets (id uuid primary key default gen_random_uuid(), user_id uuid, category text, amount numeric, updated_at timestamptz);
create or replace function public.zad_intent_money_fields(p jsonb, p_new boolean) returns text language sql immutable as $$ select null::text $$;
alter table public.zad_obligations add column if not exists id uuid default gen_random_uuid();
alter table public.zad_transactions
  add column if not exists id uuid default gen_random_uuid(), add column if not exists linked_obligation_id uuid,
  add column if not exists wallet text default 'card', add column if not exists transfer_to text, add column if not exists source_type text,
  add column if not exists merchant_name text, add column if not exists for_person text, add column if not exists currency text,
  add column if not exists title text;
