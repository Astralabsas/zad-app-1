-- Scratch database only: the live shapes 20261207000000_regional_priors.sql touches.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
create schema auth;
create table auth.users (id uuid primary key);
grant usage on schema auth, public to anon, authenticated, service_role;
create table public.zad_customer_profile (user_id uuid primary key references auth.users(id) on delete cascade);
