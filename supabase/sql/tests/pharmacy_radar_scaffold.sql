-- Scratch only, after the purchase door chain (… 20261208000200): what 20261223000000 reads. Never against live.
\set ON_ERROR_STOP on
alter table public.family_members add column if not exists role text;
alter table public.family_members add column if not exists member_kind text;
alter table public.zad_pharmacy_items add column if not exists is_private boolean not null default false;
create table if not exists public.zad_users (
  id uuid primary key, country text, travel_country text, travel_since timestamptz, sleep_bed time, sleep_wake time);
create table if not exists public.zad_customer_profile (user_id uuid primary key, city text);
create or replace function public.zad_is_minor_user(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and exists (select 1 from public.family_members where user_id = p_who and role = 'child');
$$;
create table if not exists public.ai_response_cache (cache_key text primary key, action text, response jsonb, created_at timestamptz default now());
insert into public.ai_response_cache (cache_key, action, response) values
  ('nearby_pois:pharmacy:30,31:3000', 'nearby_pois', '{"stores":[{"name":"x"}]}'), ('other:1', 'x', '{}');
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'Africa/Cairo' $$;
