-- Scratch shape for urgent_unconfirmed_test.sql (E29-1): only what 20261128140000 and 20261202210000 read.
-- zad_family_share_granted and zad_is_minor_user are copies of the live bodies (20261001130000, 20261128190000). Never against live.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
create schema if not exists auth;
create table auth.users (id uuid primary key);
-- سياسة RLS بتاعة 20261202230000 محتاجة الدالة موجودة.
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid not null, user_id uuid, alias text, role text not null default 'member',
  member_kind text, created_at timestamptz not null default now());
create table public.zad_family_shares (
  family_id uuid not null, owner_id uuid not null, viewer_id uuid not null, scope text not null, status text not null,
  unique (owner_id, viewer_id, scope));
create table public.zad_household_members (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, display_name text not null, kind text not null,
  linked_user_id uuid, guardian_member_id uuid, archived_at timestamptz);
create table public.zad_users (id uuid primary key, country text);
create function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'UTC' $$;
create table public.zad_pharmacy_items (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, name text not null, dose_times text,
  remaining_quantity integer not null default 10, has_invalid_dose_time boolean not null default false,
  is_private boolean not null default false, for_person text, family_member_id uuid,
  created_at timestamptz not null default now() - interval '3 days');
create table public.zad_pharmacy_doses (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, item_id uuid not null,
  scheduled_at timestamptz, taken_at timestamptz, status text not null);
create table public.zad_dose_log (id uuid primary key default gen_random_uuid(), user_id uuid, pharmacy_item_id uuid, taken_at timestamptz);
create table public.zad_dose_snoozes (user_id uuid, item_id uuid, scheduled_at timestamptz, snooze_until timestamptz);
create table public.zad_appointments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, title text not null, kind text not null default 'medical',
  starts_at timestamptz not null, recurrence text not null default 'once', status text not null default 'upcoming', for_person text);
create table public.zad_voice_moments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, moment text not null,
  facts jsonb not null default '{}'::jsonb, dedupe_key text not null, status text not null default 'pending',
  created_at timestamptz not null default now(), unique (user_id, dedupe_key));

create function public.zad_family_share_granted(p_viewer uuid, p_owner uuid, p_scope text)
returns boolean language sql stable security definer set search_path = public as $$
  select p_viewer = p_owner or exists (
    select 1 from public.zad_family_shares s
      join public.family_members fo on fo.user_id = s.owner_id and fo.family_id = s.family_id
      join public.family_members fv on fv.user_id = s.viewer_id and fv.family_id = s.family_id
     where s.owner_id = p_owner and s.viewer_id = p_viewer and s.scope = p_scope and s.status = 'granted');
$$;
create function public.zad_is_minor_user(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and (
    exists (select 1 from public.family_members where user_id = p_who and role = 'child')
    or exists (select 1 from public.zad_household_members where linked_user_id = p_who and kind = 'child' and archived_at is null));
$$;
-- التريجر نفسه من 20261001140000؛ المايجريشنز بتستبدل الدالة بس.
create function public.zad_family_dose_missed_fanout() returns trigger language plpgsql as $$ begin return new; end $$;
create trigger family_dose_missed after insert on public.zad_voice_moments
  for each row execute function public.zad_family_dose_missed_fanout();
