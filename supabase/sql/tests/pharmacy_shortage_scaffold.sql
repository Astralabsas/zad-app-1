-- Scaffold for pharmacy_shortage_test.sql, on top of scratch_scaffold.sql. Trimmed to the columns the function reads. Scratch only.
\set ON_ERROR_STOP on
alter table public.zad_users add column country text, add column last_lat double precision, add column last_lon double precision,
  add column last_location_at timestamptz, add column sleep_bed time, add column sleep_wake time;
create function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'Africa/Cairo' $$;
alter table public.zad_pharmacy_items add column is_private boolean not null default false;
alter table public.app_notifications add column dedupe_key text;
