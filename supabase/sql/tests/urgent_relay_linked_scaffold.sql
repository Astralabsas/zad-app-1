-- بند ٥: after the urgent_relay chain. Minimal copies of the link, medicine-share and custody objects
-- (20261203040000, 20261203180000, 20261206000000): only the columns the relay reads. Never against live.
\set ON_ERROR_STOP on
create table public.zad_family_links (
  id uuid primary key default gen_random_uuid(), family_id uuid not null, other_family_id uuid,
  status text not null default 'active', invited_by uuid, accepted_by uuid);
create table public.zad_home_link_med_shares (
  link_id uuid not null, owner_id uuid not null, viewer_id uuid not null, owner_family uuid not null, viewer_family uuid not null);
create table public.zad_custody_children (
  id uuid primary key default gen_random_uuid(), link_id uuid not null, family_a uuid not null, family_b uuid not null,
  a_member_id uuid, a_name text, b_member_id uuid, b_name text);
create table public.zad_custody_schedules (
  id uuid primary key default gen_random_uuid(), child_id uuid not null, status text not null);
create or replace function public.zad_home_link_adult(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_urgent_is_adult(p_who) $$;
create or replace function public.zad_home_member(p_who uuid, p_family uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.family_members where user_id = p_who and family_id = p_family) $$;
create or replace function public.zad_home_link_manager(p_who uuid, p_family uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.family_members where user_id = p_who and family_id = p_family and role = 'admin') $$;
create or replace function public.zad_home_link_joins(p_link uuid, p_a uuid, p_b uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.zad_family_links l where l.id = p_link and l.status = 'active'
    and ((l.family_id = p_a and l.other_family_id = p_b) or (l.family_id = p_b and l.other_family_id = p_a))) $$;
