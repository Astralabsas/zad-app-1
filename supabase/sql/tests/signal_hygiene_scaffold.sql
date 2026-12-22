-- 20261233400000 (signal hygiene) on top of the learned_pending_link chain. Adds what the migration touches that the chain lacks.
-- Never against live.
\set ON_ERROR_STOP on
alter table public.zad_life_events add column decided_at timestamptz;
create table public.zad_insights (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default 'x', dedupe_key text not null, unique (user_id, dedupe_key));
create table public.zad_notification_reads (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null default 'appointment', extracted jsonb not null default '{}');
