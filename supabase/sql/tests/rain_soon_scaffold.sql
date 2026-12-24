-- What 20261115010000_rain_soon.sql reads beyond scratch_scaffold.sql, as live 2026-11-15.
alter table auth.users add column if not exists last_sign_in_at timestamptz;
alter table public.zad_users add column if not exists country text;
alter table public.zad_users add column if not exists travel_country text;
create table public.zad_chat_turns (id uuid primary key default gen_random_uuid(), user_id uuid, role text, text text, created_at timestamptz default now());
create table public.zad_voice_moments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, moment text not null,
  facts jsonb not null default '{}'::jsonb, dedupe_key text not null, status text not null default 'pending',
  created_at timestamptz not null default now(), unique (user_id, dedupe_key)
);
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$
  select case upper(coalesce(p_country, '')) when 'SA' then 'Asia/Riyadh' else 'Africa/Cairo' end $$;
-- What 20261234040000_voice_and_home_state_pace.sql touches on top of that (rain_every_hour_test.sql).
create table public.telegram_bindings (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, chat_id bigint, bound_at timestamptz);
create schema cron;
create table cron.job (jobid bigserial primary key, jobname text unique, schedule text, command text);
create function cron.unschedule(p text) returns boolean language sql as $$ delete from cron.job where jobname = p returning true $$;
create function cron.schedule(n text, s text, c text) returns bigint language sql as
  $$ insert into cron.job (jobname, schedule, command) values (n, s, c) returning jobid $$;
