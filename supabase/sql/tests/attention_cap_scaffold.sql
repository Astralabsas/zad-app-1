-- Scratch shape for attention_cap_test.sql (4.2). Never against live.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
create table public.zad_users (id uuid primary key, timezone text);
create or replace function public.zad_valid_timezone(p_tz text) returns boolean language sql stable as $$
  select p_tz is not null and exists (select 1 from pg_catalog.pg_timezone_names n where n.name = p_tz) $$;
