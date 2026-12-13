-- Scratch shape for person_registry_test.sql (2.2): the tables the person registry migration touches. Never against live.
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
create or replace function auth.role() returns text language sql stable as $$ select 'authenticated' $$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;
create table public.family_groups (id uuid primary key default gen_random_uuid(), invite_code text);
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid not null references public.family_groups(id),
  user_id uuid references auth.users(id) on delete cascade, role text not null default 'member', alias text,
  member_kind text, birth_year integer);
create or replace function public.zad_is_family_admin(p_family uuid) returns boolean language sql stable security definer as $$
  select exists (select 1 from public.family_members where family_id = p_family and user_id = auth.uid() and role = 'admin') $$;
create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null, kind text not null check (kind in ('self', 'adult', 'child', 'elder')),
  birth_year int, linked_user_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), archived_at timestamptz,
  family_member_id uuid references public.family_members(id) on delete set null,
  synced_from_family boolean not null default false);
create table public.zad_transactions (id uuid primary key default gen_random_uuid(), user_id uuid not null, for_person text);
create table public.zad_pharmacy_items (id uuid primary key default gen_random_uuid(), user_id uuid not null, for_person text);
create table public.zad_school_timetable (id uuid primary key default gen_random_uuid(), user_id uuid not null, person text not null);
create table public.zad_documents (id uuid primary key default gen_random_uuid(), user_id uuid not null, holder text not null default '');
create table public.zad_relative_care (owner_id uuid not null, person text not null, primary key (owner_id, person));
