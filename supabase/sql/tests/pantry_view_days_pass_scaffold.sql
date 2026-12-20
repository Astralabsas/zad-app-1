-- On top of pantry_view_scaffold.sql: the readings table zad_view_pantry reads since 20261233230000. Scratch only.
\set ON_ERROR_STOP on
create table public.zad_inventory_observations (id uuid primary key default gen_random_uuid(), user_id uuid not null, item_name text not null,
  qty numeric not null, observed_at timestamptz not null default now(), source text, created_at timestamptz default now());
