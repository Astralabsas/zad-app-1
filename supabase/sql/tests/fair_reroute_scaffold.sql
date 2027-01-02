-- Scratch table needed by 20261234300000_fair_reroute.sql above errand_lifecycle_scaffold. Never against live.
\set ON_ERROR_STOP on
create table if not exists public.family_chores (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null,
  assigned_to uuid not null,
  title text not null default '',
  is_completed boolean not null default false,
  completed_at timestamptz
);
