-- On top of scratch_scaffold.sql + worlds_scaffold.sql: telegram_bindings as live (20260730150000), which
-- zad_family_partners (20261130110000) reads. Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create table if not exists public.telegram_bindings (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, chat_id bigint,
  binding_code text not null default gen_random_uuid()::text, code_expires_at timestamptz not null default now() + interval '1 day',
  bound_at timestamptz, created_at timestamptz not null default now());

-- zad_customer_profile (20260914012000) trimmed to what zad_family_partners (20261130130000) reads.
create table if not exists public.zad_customer_profile (
  user_id uuid primary key references auth.users(id) on delete cascade,
  household_role text check (household_role is null or household_role in
    ('father', 'mother', 'husband', 'wife', 'son', 'daughter', 'single', 'student', 'grandparent', 'other')));
