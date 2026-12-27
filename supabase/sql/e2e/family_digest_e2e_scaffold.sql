-- P2.8 e2e: أقل الجداول اللي موجز الصبح (`runFamilyDigest`) بيلمسها، بنفس أعمدة الإنتاج (backfill_family_tables، pharmacy، family_shares_by_consent،
-- events_ledger، visibility_matrix). السكربت بيحمّل بعده مايجريشنز 20261128270000 و20261201020000 الحقيقية. Postgres محلي بس — مش الحي أبداً.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
do $$ begin create role authenticator noinherit login password 'pg'; exception when duplicate_object then null; end $$;
grant anon, authenticated, service_role to authenticator;
create extension if not exists "uuid-ossp";
create schema if not exists auth;
create table auth.users (id uuid primary key);
-- سياسة قراية السجل (20261201020000) بتستعمل auth.uid().
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claims', true)::jsonb ->> 'sub', '')::uuid $$;
grant usage on schema auth to service_role, anon, authenticated;
grant usage on schema public to anon, authenticated, service_role;
-- الجداول بعد كده (ومنها zad_family_digest_log من المايجريشن) تتمنح لمفتاح الخدمة أوتوماتيك.
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant all on sequences to service_role;

create table public.family_groups (id uuid primary key default gen_random_uuid(), invite_code text not null, created_at timestamptz default now());
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid, user_id uuid, role text default 'member', alias text,
  created_at timestamptz default now(), balance numeric default 0, savings_goal numeric default 0, zad_id text,
  last_seen_at timestamptz default timezone('utc', now()), daily_limit numeric, weekly_limit numeric,
  is_home boolean not null default true, child_mode boolean not null default false);
create table public.family_chores (
  id uuid primary key default uuid_generate_v4(), family_id uuid not null, assigned_to uuid not null, title text not null,
  due_date text, is_completed boolean not null default false, created_at timestamptz default timezone('utc', now()),
  reward_amount numeric default 0);
create table public.zad_pharmacy_items (
  id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete cascade, name text not null,
  active_ingredient text, units_per_dose numeric, category text not null default 'عام', dosage text, remaining_quantity integer not null default 1,
  unit text not null default 'قرص', daily_dose_count integer not null default 1, expiry_date text,
  price double precision not null default 0.0, is_recurring boolean not null default false,
  family_member_id uuid references public.family_members(id) on delete set null, created_at timestamptz default now(),
  is_private boolean not null default false);
create table public.zad_family_shares (
  id uuid primary key default gen_random_uuid(), family_id uuid not null references public.family_groups(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade, viewer_id uuid not null references auth.users(id) on delete cascade,
  scope text not null check (scope in ('medicines', 'spending', 'tasks')),
  status text not null default 'pending' check (status in ('pending', 'granted', 'declined', 'revoked')),
  requested_at timestamptz not null default now(), decided_at timestamptz,
  constraint zad_family_shares_not_self check (owner_id <> viewer_id),
  constraint zad_family_shares_one_per_scope unique (owner_id, viewer_id, scope));
create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null, kind text not null check (kind in ('self', 'adult', 'child', 'elder')), birth_year int,
  linked_user_id uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
  archived_at timestamptz, unique (id, user_id));

grant select, insert on auth.users to service_role;
-- مستخدمين البذر (الـTS بيبذر باقي الجداول؛ auth.users مش بيتشاف من PostgREST).
insert into auth.users values
  ('a0000000-0000-0000-0000-000000000001'), ('a0000000-0000-0000-0000-000000000002'), ('a0000000-0000-0000-0000-000000000003'),
  ('a0000000-0000-0000-0000-000000000004'), ('b0000000-0000-0000-0000-000000000001'), ('c0000000-0000-0000-0000-000000000001');
