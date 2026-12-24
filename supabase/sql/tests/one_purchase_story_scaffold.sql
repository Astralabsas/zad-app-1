-- One purchase, every place it touches («اشتريت دوا الضغط لماما بـ 120»): the rest of the shape for one_purchase_story_test.sql.
-- Scratch database only. Runs after the purchase door chain and pharmacy_radar_scaffold + 20261223000000, before the write
-- door (20261121160000 … 20261122030000) and 20261233930000; the exact order is the CI LIST line in edge-functions.yml.
\set ON_ERROR_STOP on

create table if not exists public.zad_users (id uuid primary key references auth.users(id) on delete cascade, name text);
alter table public.zad_users add column if not exists name text;
alter table public.zad_pharmacy_items
  add column if not exists dosage text, add column if not exists daily_dose_count integer not null default 1,
  add column if not exists is_recurring boolean not null default false, add column if not exists dose_times text,
  add column if not exists for_person text, add column if not exists is_private boolean not null default false;
alter table public.zad_transactions add column if not exists for_person text;

-- Consent to follow medicines, as in commit_intent_pharmacy_scaffold.sql.
create table public.scratch_medicine_grants (viewer uuid, owner uuid);
create or replace function public.zad_family_share_granted(p_viewer uuid, p_owner uuid, p_scope text) returns boolean
language sql security definer set search_path = public as $$
  select p_scope = 'medicines' and exists (select 1 from public.scratch_medicine_grants where viewer = p_viewer and owner = p_owner) $$;

-- The refill task (20261202090000), trimmed, with its live guards in one (20260921150000, 20261202010000, 20261202090000):
-- a customer's own session closes it only inside a server function that raised the flags.
create table public.family_chores (id uuid primary key default gen_random_uuid(), family_id uuid, title text,
  source_kind text, source_ref uuid, is_completed boolean not null default false, completed_at timestamptz, completed_by uuid);
create function public.scratch_chore_guard() returns trigger language plpgsql as $$
begin
  if auth.uid() is not null and new.is_completed is distinct from old.is_completed
     and (coalesce(current_setting('zad.family_ledger', true), '') <> 'on' or coalesce(current_setting('zad.medicine_task', true), '') <> 'on') then
    raise exception 'use_medicine_task_done' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger scratch_chore_guard before update on public.family_chores for each row execute function public.scratch_chore_guard();
