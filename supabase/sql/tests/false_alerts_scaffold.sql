-- On top of the loop guard's chain: what the owner's hourly watch and weekly report read (live columns), pg_cron as far
-- as the migrations use it, and an admin sender that keeps the message instead of sending it.
\set ON_ERROR_STOP on

create schema if not exists cron;
create table if not exists cron.job (jobname text primary key, schedule text, command text);
create or replace function cron.unschedule(p_name text) returns boolean language sql as
  $$ delete from cron.job where jobname = p_name returning true $$;
create or replace function cron.schedule(p_name text, p_schedule text, p_command text) returns bigint language sql as
  $$ insert into cron.job values (p_name, p_schedule, p_command)
     on conflict (jobname) do update set schedule = excluded.schedule, command = excluded.command returning 1::bigint $$;

create table if not exists public._admin_sent (title text, body text);
create or replace function public.zad_notify_admin(p_title text, p_body text) returns void language sql as
  $$ insert into public._admin_sent values (p_title, p_body) $$;
create or replace function public.zad_eval_verdict(p_day date default current_date) returns jsonb language sql as
  $$ select jsonb_build_object('finished', false, 'green', false) $$;

create table if not exists public.zad_product_events (
  id bigserial primary key, user_id uuid, name text not null, at timestamptz not null default now());
alter table public.zad_users add column if not exists country text;
alter table public.zad_users add column if not exists created_at timestamptz default now();
alter table public.zad_transactions add column if not exists is_expense boolean default true;
create table if not exists public.zad_customer_profile (user_id uuid primary key, city text);
alter table public.zad_customer_profile add column if not exists city text;
create table if not exists public.zad_health_daily (
  day date, user_id uuid, brain_runs int, brain_runs_failed int, brain_cost_usd numeric, brain_p90_secs numeric,
  guardian_delivered int, guardian_replied int, guardian_acted int);
create table if not exists public.zad_eval_nights (day date primary key, run_id uuid);
create table if not exists public.user_behavior_profile (user_id uuid primary key, item_cycles jsonb default '[]');
create table if not exists public.zad_brain_runs (user_id uuid, status text, error text, started_at timestamptz default now());
create table if not exists public.zad_support_tickets (
  user_id uuid, subject text, message text, created_at timestamptz default now());
