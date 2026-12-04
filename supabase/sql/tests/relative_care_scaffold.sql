-- Scratch shape for relative_care_test.sql: only the columns 20261204000000 reads. zad_is_minor_user is a stand-in
-- (the live one is 20261128190000). Never against live.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
create schema if not exists auth;
create table auth.users (id uuid primary key);
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid not null, user_id uuid, role text not null, alias text);
create or replace function public.zad_is_minor_user(p_who uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.family_members where user_id = p_who and role = 'child') $$;
create table public.app_notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid, title text, message text, is_read boolean);
create table public.zad_users (id uuid primary key, country text);
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'UTC' $$;
create table public.zad_pharmacy_items (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, name text not null, dose_times text,
  for_person text, family_member_id uuid, is_private boolean not null default false,
  remaining_quantity integer not null default 10, has_invalid_dose_time boolean not null default false,
  created_at timestamptz not null default now() - interval '3 days');
create table public.zad_pharmacy_doses (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, item_id uuid not null,
  scheduled_at timestamptz, taken_at timestamptz, status text not null);
create table public.zad_dose_log (id uuid primary key default gen_random_uuid(), user_id uuid, pharmacy_item_id uuid, taken_at timestamptz);
create table public.zad_dose_snoozes (user_id uuid, item_id uuid, scheduled_at timestamptz, snooze_until timestamptz);
create table public.zad_voice_moments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, moment text not null,
  facts jsonb not null default '{}'::jsonb, dedupe_key text not null, status text not null default 'pending',
  created_at timestamptz not null default now(), unique (user_id, dedupe_key));
-- stand-in for 20261001140000's trigger function: it only records that it ran.
create table public.scratch_fanout (moment_id uuid);
create or replace function public.zad_family_dose_missed_fanout() returns trigger
language plpgsql security definer set search_path = public as $$
begin insert into public.scratch_fanout values (new.id); return new; end $$;
