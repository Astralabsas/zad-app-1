-- What 20261231860000 reads beyond the pantry-opened chain.
alter table public.zad_inventory add column if not exists rate_override_per_day numeric;
create table if not exists public.zad_forecasts (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, kind text not null, subject text,
  made_at timestamptz not null, due_at timestamptz not null, predicted numeric not null, settled_at timestamptz);
create or replace function public.zad_inventory_name_key(p text) returns text language sql immutable as $$ select lower(trim(p)) $$;
