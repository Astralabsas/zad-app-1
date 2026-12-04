-- On top of restock_alert_dispatch_scaffold.sql, before 20261106113500_occasional_counts_receipts: the family
-- columns and the purchase history the household/occasional rules read. Scratch only.

\set ON_ERROR_STOP on

alter table public.zad_inventory add column family_id uuid, add column restock_mode text, add column created_at timestamptz default now();
alter table public.zad_shopping_list add column family_id uuid;
create table public.zad_inventory_observations (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, item_name text not null,
  qty numeric not null, observed_at timestamptz not null default now(), source text not null);
