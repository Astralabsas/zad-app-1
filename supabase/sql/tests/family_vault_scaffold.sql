-- Scratch only, after scratch_scaffold.sql: the flags table and zad_flag that 20261232060000 defines. Never against live.
\set ON_ERROR_STOP on
create table if not exists public.zad_server_flags (key text primary key, enabled boolean not null default false, updated_at timestamptz);
create or replace function public.zad_flag(p_key text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select enabled from public.zad_server_flags where key = p_key), false) $$;
grant execute on function public.zad_flag(text) to authenticated, service_role;
