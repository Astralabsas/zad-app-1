-- On top of the shortage_price_floor_test chain, for shortage_name_key_test.sql: zad_consumption's
-- live timestamp (0001_zad_brain). Scratch only.

\set ON_ERROR_STOP on

alter table public.zad_consumption add column if not exists last_computed_at timestamptz not null default now();
