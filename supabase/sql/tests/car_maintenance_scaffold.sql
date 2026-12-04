-- Extra scratch shape for car_maintenance_test.sql (after the home chain): the market column and timezone function the
-- car functions read, and agent_tasks as the reminder writes it. Never against live.
\set ON_ERROR_STOP on
alter table public.zad_users add column if not exists country text;
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$
  select case p_country when 'SA' then 'Asia/Riyadh' else 'Africa/Cairo' end $$;
create table public.agent_tasks (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null default 'reminder', task_description text not null, status text not null default 'pending',
  scheduled_for timestamptz not null, created_at timestamptz not null default now(), updated_at timestamptz);
