-- Scratch shape for jobs_in_parts_test.sql: the live columns of pg_cron and pg_net that the migration touches.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only - this is a real Supabase database';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role; end if;
end $$;
create schema cron;
create table cron.job (jobid bigserial primary key, jobname text unique, schedule text, command text);
create table cron.job_run_details (runid bigserial primary key, jobid bigint, status text, end_time timestamptz);
create function cron.unschedule(p text) returns boolean language sql as $$ delete from cron.job where jobname = p returning true $$;
create function cron.schedule(n text, s text, c text) returns bigint language sql as
  $$ insert into cron.job (jobname, schedule, command) values (n, s, c) returning jobid $$;
insert into cron.job (jobname, schedule, command) values
  ('nightly-dream-reflection', '17 3 * * *', 'old'), ('brain-daily-analysis', '53 4 * * *', 'old'),
  ('cron-history-prune-daily', '37 2 * * *', 'old');
create schema net;
create table net._http_response (status_code int, content text, timed_out boolean, error_msg text, created timestamptz default now());
create table net.sent (body jsonb);
create function net.http_post(url text, headers jsonb, body jsonb, timeout_milliseconds int) returns bigint language sql as
  $$ insert into net.sent values (body) returning 1::bigint $$;
create function public.zad_cron_secret(p_name text) returns text language sql as $$ select 's' $$;
