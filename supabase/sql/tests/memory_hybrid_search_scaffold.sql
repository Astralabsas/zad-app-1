-- zad_household_members as the live table has it (same shape as memory_temporal_scaffold.sql), for the chain
-- scratch_scaffold, memory_scaffold, THIS, then the memory migrations: 20261122150000 adds zad_memory.member_id
-- pointing at it. Needs pgvector (memory_scaffold does).

\set ON_ERROR_STOP on

create table if not exists public.zad_household_members (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null check (length(btrim(display_name)) between 1 and 60),
  kind text not null check (kind in ('self', 'adult', 'child', 'elder')),
  birth_year int, linked_user_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), archived_at timestamptz,
  unique (id, user_id)
);
