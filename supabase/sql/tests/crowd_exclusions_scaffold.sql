-- Stand-ins 20261202200000_crowd_exclusions needs on top of scratch_scaffold, household/deals/occasional
-- scaffolds: the minor rule exactly as 20261128190000, the profile city, zad_events as the trend read uses it,
-- cron/admin stubs and the tables the founder report reads. Never against live.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), linked_user_id uuid, kind text, archived_at timestamptz);
create function public.zad_is_minor_user(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and (
    exists (select 1 from public.family_members where user_id = p_who and role = 'child')
    or exists (select 1 from public.zad_household_members
                where linked_user_id = p_who and kind = 'child' and archived_at is null));
$$;
revoke all on function public.zad_is_minor_user(uuid) from public, anon, authenticated;
grant execute on function public.zad_is_minor_user(uuid) to service_role;

create table public.zad_customer_profile (user_id uuid primary key, city text, household_size int);
alter table public.zad_users add column if not exists created_at timestamptz default now();
alter table public.zad_transactions add column if not exists category text;
alter table public.zad_shopping_list add column if not exists created_at timestamptz not null default now();
alter table public.zad_shopping_list add column if not exists family_id uuid;
create table public.zad_events (
  id bigserial primary key, user_id uuid, kind text, payload jsonb, occurred_at timestamptz not null default now());

-- founder channel (20261107101500, 20261107113000)
create schema if not exists cron;
create table if not exists cron.job (jobname text primary key, schedule text, command text);
create or replace function cron.unschedule(p_name text) returns boolean language sql as
  $$ delete from cron.job where jobname = p_name returning true $$;
create or replace function cron.schedule(p_name text, p_schedule text, p_command text) returns bigint language sql as
  $$ insert into cron.job values (p_name, p_schedule, p_command)
     on conflict (jobname) do update set schedule = excluded.schedule, command = excluded.command returning 1::bigint $$;
create or replace function public.zad_notify_admin(p_title text, p_body text) returns void language sql as $$ select $$;
create table if not exists public.zad_product_events (id bigserial, user_id uuid, name text, at timestamptz);
create table if not exists public.zad_health_daily (
  day date, user_id uuid, brain_runs int, brain_runs_failed int, brain_cost_usd numeric, brain_p90_secs numeric,
  guardian_delivered int, guardian_replied int, guardian_acted int);
create table if not exists public.zad_eval_nights (day date primary key, run_id uuid);
create or replace function public.zad_eval_verdict(p_day date) returns jsonb language sql as
  $$ select '{"green": true, "finished": true}'::jsonb $$;
create table if not exists public.user_behavior_profile (user_id uuid primary key, item_cycles jsonb default '[]');
create table if not exists public.zad_support_tickets (
  id uuid default gen_random_uuid(), user_id uuid, topic text, subject text, message text, status text,
  created_at timestamptz default now());
create table if not exists public.zad_brain_runs (
  user_id uuid, status text, error text, started_at timestamptz default now());

-- Crowd floor (20261011250000) patches this before 20261020120000 replaces it, as live.
create function public._agent_predicted_shortage_for_user(p_user uuid) returns void language plpgsql as $$
begin perform 1 from public.price_index pi where pi.id > 0 and pi.price > 0; end $$;
