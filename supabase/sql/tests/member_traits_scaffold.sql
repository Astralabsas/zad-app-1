-- Scratch database only: the live shapes 20261205200000_member_traits.sql reads.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb ->> 'sub', '')::uuid $$;
grant usage on schema auth, public to anon, authenticated, service_role;

create table public.zad_users (id uuid primary key references auth.users(id) on delete cascade);
create table public.family_groups (id uuid primary key);
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid references public.family_groups(id), user_id uuid,
  role text default 'member', alias text, member_kind text, birth_year integer, created_at timestamptz default now());
create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null, kind text not null, birth_year int,
  linked_user_id uuid references auth.users(id) on delete set null, archived_at timestamptz);
create table public.zad_member_facts (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  member_id uuid not null references public.zad_household_members(id) on delete cascade, key text not null,
  value text not null, source text not null, expires_at timestamptz, denied_at timestamptz,
  updated_at timestamptz not null default now());
create table public.zad_transactions (
  id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete cascade,
  amount numeric, category text, merchant_name text, title text, is_expense boolean default true,
  txn_kind text default 'expense', for_person text, created_at timestamptz not null default now());
create table public.zad_obligations (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  title text not null, provider text, kind text not null default 'rent', recurrence text not null default 'monthly',
  active boolean not null default true, confirmed boolean not null default true,
  created_at timestamptz not null default now());
create table public.zad_subscriptions (
  id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete cascade,
  title text, provider text, category text, is_active boolean default true, created_at timestamptz default now());
create table public.zad_appointments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  title text not null, kind text not null default 'personal', recurrence text not null default 'once',
  status text not null default 'upcoming', notes text, place_label text, for_person text,
  family_member_id uuid references public.family_members(id) on delete set null,
  updated_at timestamptz not null default now());

-- 20261128190000_visibility_matrix.sql
create function public.zad_is_minor_user(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and (
    exists (select 1 from public.family_members where user_id = p_who and role = 'child')
    or exists (select 1 from public.zad_household_members
                where linked_user_id = p_who and kind = 'child' and archived_at is null));
$$;
revoke all on function public.zad_is_minor_user(uuid) from public, anon, authenticated;

-- Supabase's default: authenticated reaches new tables unless a migration revokes it.
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
