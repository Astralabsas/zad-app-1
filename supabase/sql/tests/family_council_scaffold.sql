-- الجداول اللي مجلس العيلة بيقراها، فوق scratch_scaffold.sql.
create table if not exists public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid not null, user_id uuid, role text,
  alias text, member_kind text, birth_year integer);
alter table public.family_members add column if not exists is_home boolean not null default true;
alter table public.family_members add column if not exists member_kind text;
create table if not exists public.zad_server_flags (key text primary key, enabled boolean not null default false);
create table if not exists public.app_notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, title varchar not null,
  message text not null, is_read boolean default false, created_at timestamptz default now());
create or replace function public.zad_is_minor_user(p_who uuid) returns boolean language sql stable security definer as $$
  select exists (select 1 from public.family_members where user_id = p_who and role = 'child') $$;
