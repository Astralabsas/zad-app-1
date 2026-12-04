-- Scratch only: the minimum 20261216000000_event_context.sql touches.
\set ON_ERROR_STOP on
do $$ begin
  create role anon nologin; create role authenticated nologin;
exception when duplicate_object then null; end $$;
create table public.zad_users (
  id uuid primary key, country text, travel_country text,
  last_lat double precision, last_lon double precision, last_location_at timestamptz);
create table public.zad_weather_cache (place_key text primary key, days jsonb not null default '[]'::jsonb);
create table public.zad_events (id serial primary key, user_id uuid not null, occurred_at timestamptz not null);
create function public.zad_market_timezone(p_country text) returns text language sql immutable as $$
  select case upper(p_country) when 'SA' then 'Asia/Riyadh' when 'AE' then 'Asia/Dubai' else 'Africa/Cairo' end
$$;
