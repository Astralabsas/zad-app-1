-- One purchase, five places («اشتريت دوا الضغط لماما بـ 120»): the rest of the shape for one_purchase_story_test.sql.
-- Scratch database only. Run in this order, each file with psql -v ON_ERROR_STOP=1:
--   the real newest purchase door chain (as pharmacy_radar_test uses it):
--     purchase_door_scaffold, purchase_lines_only_scaffold, 20261019180000, 20261019200000, 20261019220000,
--     quantity_triggers_scaffold, 20261020110000, 20261102060000, inventory_keys_scaffold, 20261104170000,
--     20261205300000, 20261208000200, pharmacy_radar_scaffold, 20261223000000
--   then this file, then the write door:
--     20261121160000, 20261121180000, 20261121200000, 20261121220000, 20261121230000, 20261122000000,
--     20261122010000, commit_intent_budgets_scaffold, 20261122020000, 20261122030000
--   then one_purchase_story_test.sql.
-- Not in the CI LIST on purpose: it is red today. Add it there when the five places pass.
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

-- Where a family member or a linked customer is told today (the bot pushes these rows to Telegram).
create table public.app_notifications (id uuid primary key default gen_random_uuid(), user_id uuid not null,
  title text, message text, is_read boolean default false, created_at timestamptz default now());
-- The open refill task (20261202090000), trimmed to what says whether it is still open.
create table public.family_chores (id uuid primary key default gen_random_uuid(), family_id uuid, title text,
  source_kind text, source_ref uuid, is_completed boolean not null default false);
