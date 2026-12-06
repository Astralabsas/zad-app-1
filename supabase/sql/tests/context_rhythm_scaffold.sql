-- On top of the household_twin chain (...20261209000100): what 20261205200000_member_traits.sql reads and the twin
-- chain's own scaffolds do not have, so the context_rhythm migration (20261231200000) can redefine
-- zad_member_trait_inferred. Scratch database only. Missing columns are added; nothing is dropped.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
alter table public.family_members add column if not exists member_kind text;
alter table public.family_members add column if not exists birth_year integer;
alter table public.family_members add column if not exists alias text;
alter table public.zad_household_members add column if not exists birth_year int;
alter table public.zad_household_members add column if not exists linked_user_id uuid;
alter table public.zad_household_members add column if not exists archived_at timestamptz;
alter table public.zad_transactions add column if not exists category text;
alter table public.zad_transactions add column if not exists merchant_name text;
alter table public.zad_transactions add column if not exists title text;
alter table public.zad_transactions add column if not exists is_expense boolean default true;
alter table public.zad_transactions add column if not exists txn_kind text default 'expense';
alter table public.zad_transactions add column if not exists for_person text;
create table if not exists public.zad_obligations (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  title text not null, provider text, kind text not null default 'rent', recurrence text not null default 'monthly',
  active boolean not null default true, confirmed boolean not null default true,
  created_at timestamptz not null default now());
create table if not exists public.zad_subscriptions (
  id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete cascade,
  title text, provider text, category text, is_active boolean default true, created_at timestamptz default now());
create table if not exists public.zad_appointments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  title text not null, kind text not null default 'personal', recurrence text not null default 'once',
  status text not null default 'upcoming', notes text, place_label text, for_person text,
  family_member_id uuid references public.family_members(id) on delete set null,
  updated_at timestamptz not null default now());
alter table public.zad_member_facts add column if not exists denied_at timestamptz;
alter table public.zad_member_facts add column if not exists expires_at timestamptz;
alter table public.zad_member_facts add column if not exists source text;
alter table public.zad_member_facts add column if not exists updated_at timestamptz not null default now();
