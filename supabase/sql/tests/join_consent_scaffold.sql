-- Scratch shape for join_consent_test.sql (2.4): the family tables the join functions touch, stub helpers. Never against live.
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
create table public.zad_users (id uuid primary key, name text);
create table public.family_groups (
  id uuid primary key default gen_random_uuid(), invite_code text not null, created_by uuid);
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid not null references public.family_groups(id),
  user_id uuid, role text not null default 'member', alias text, zad_id text,
  invited_by uuid, member_kind text, birth_year integer);
create table public.zad_family_join_attempts (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, succeeded boolean not null,
  attempted_at timestamptz not null default now());
create table public.app_notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, title varchar not null, message text not null,
  is_read boolean default false, created_at timestamptz default now(), dedupe_key text, source text);
create or replace function public.zad_family_member_code() returns text language sql volatile as $$ select substr(md5(random()::text), 1, 8) $$;
create or replace function public.zad_inventory_backfill_on_family_join(p uuid) returns void language sql as $$ select $$;
create or replace function public.zad_is_minor_user(p uuid) returns boolean language sql as $$ select false $$;
