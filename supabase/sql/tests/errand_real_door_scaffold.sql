-- م١ الشريحة ١: رحلة الطلب فوق باب الشرا الحقيقي (private.zad_record_purchase_impl بكل ميجريشناته).
-- بيتشغّل بعد سلسلة باب الشرا (purchase_door_scaffold ... medicine_scan_prices) ومكان person_registry_scaffold
-- في سلسلة الطلب: بيكمّل الأعمدة والجداول اللي الاتنين محتاجينها من غير ما يعيد اللي اتعمل. Never against live.
\set ON_ERROR_STOP on
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create or replace function auth.role() returns text language sql stable as $$
  select coalesce(nullif(current_setting('t.role', true), ''), 'authenticated') $$;
grant execute on function auth.uid() to authenticated;
alter table public.family_groups add column if not exists invite_code text;
alter table public.family_members add column if not exists id uuid default gen_random_uuid();
alter table public.family_members add column if not exists role text not null default 'member';
alter table public.family_members add column if not exists alias text;
alter table public.family_members add column if not exists member_kind text;
alter table public.family_members add column if not exists birth_year integer;
alter table public.family_members add primary key (id);
create or replace function public.zad_is_family_admin(p_family uuid) returns boolean language sql stable security definer as $$
  select exists (select 1 from public.family_members where family_id = p_family and user_id = auth.uid() and role = 'admin') $$;
create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null, kind text not null check (kind in ('self', 'adult', 'child', 'elder')),
  birth_year int, linked_user_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), archived_at timestamptz,
  family_member_id uuid references public.family_members(id) on delete set null,
  synced_from_family boolean not null default false);
alter table public.zad_transactions add column if not exists for_person text;
alter table public.zad_pharmacy_items add column if not exists for_person text;
create table public.zad_school_timetable (id uuid primary key default gen_random_uuid(), user_id uuid not null, person text not null);
create table public.zad_documents (id uuid primary key default gen_random_uuid(), user_id uuid not null, holder text not null default '');
create table public.zad_relative_care (owner_id uuid not null, person text not null, primary key (owner_id, person));
-- agent_mesh_scaffold بدون اللي سلسلة باب الشرا عملته.
create table if not exists public.zad_server_flags (key text primary key, enabled boolean not null default false);
create or replace function public.zad_is_minor_user(p_who uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.family_members where user_id = p_who and role = 'child') $$;
create table public.zad_custody_children (
  id uuid primary key default gen_random_uuid(), family_a uuid not null references public.family_groups(id),
  family_b uuid not null references public.family_groups(id),
  a_member_id uuid references public.family_members(id), a_name text,
  b_member_id uuid references public.family_members(id), b_name text);
create table public.zad_custody_schedules (
  id uuid primary key default gen_random_uuid(), child_id uuid not null references public.zad_custody_children(id),
  status text not null);
