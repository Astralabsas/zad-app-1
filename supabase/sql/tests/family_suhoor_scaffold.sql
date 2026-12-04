-- Scratch only, after the glucose door chain: what 20261221000000 reads. Never against live.
\set ON_ERROR_STOP on
alter table public.family_members add column if not exists member_kind text;
alter table public.zad_users add column if not exists country text;
alter table public.zad_users drop column if exists sleep_bed, drop column if exists sleep_wake;
alter table public.zad_users add column sleep_bed time, add column sleep_wake time;
create table if not exists public.zad_appointments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, starts_at timestamptz not null,
  recurrence text not null default 'once', status text not null default 'upcoming');
create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$
  select case upper(p_country) when 'SA' then 'Asia/Riyadh' else 'Africa/Cairo' end $$;
