-- سلسلة الدوا (20261202090000): اللي المايجريشن محتاجاه فوق scratch_scaffold + family_responsibility_scaffold.
-- zad_pharmacy_items زي الحي (is_private وfor_person)، zad_pharmacy_restocks زي 20260921140000، وzad_users/zad_market_timezone
-- بالأعمدة اللي بيقراها الكشف. Scratch only.
\set ON_ERROR_STOP on
alter table public.zad_pharmacy_items add column if not exists is_private boolean not null default false;
alter table public.zad_pharmacy_items add column if not exists for_person text;
create table public.zad_pharmacy_restocks (
  id uuid primary key, user_id uuid not null, item_id uuid not null references public.zad_pharmacy_items(id) on delete cascade,
  quantity integer not null check (quantity between 1 and 10000), created_at timestamptz not null default now());
alter table public.zad_users add column country text, add column last_lat double precision, add column last_lon double precision,
  add column last_location_at timestamptz, add column sleep_bed time, add column sleep_wake time;
create function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'Africa/Cairo' $$;
