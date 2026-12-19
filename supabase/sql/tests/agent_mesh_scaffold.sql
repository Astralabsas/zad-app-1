-- 8.1: what 20261233060000 reads, after person_registry_scaffold + member_relations + person_registry. Never against live.
\set ON_ERROR_STOP on
create table public.zad_server_flags (key text primary key, enabled boolean not null default false);
create function public.zad_is_minor_user(p_who uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.family_members where user_id = p_who and role = 'child') $$;
-- Columns as in 20261206000000_custody_schedule.sql.
create table public.zad_custody_children (
  id uuid primary key default gen_random_uuid(), family_a uuid not null references public.family_groups(id),
  family_b uuid not null references public.family_groups(id),
  a_member_id uuid references public.family_members(id), a_name text,
  b_member_id uuid references public.family_members(id), b_name text);
create table public.zad_custody_schedules (
  id uuid primary key default gen_random_uuid(), child_id uuid not null references public.zad_custody_children(id),
  status text not null);
