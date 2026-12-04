-- E29 linked-home medicines, after the home_links chain: the pharmacy columns the read returns (and the private ones it
-- must not), and app_notifications with its dedupe index, as live. Never against live.
\set ON_ERROR_STOP on
create table public.zad_pharmacy_items (id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade, name text not null, dosage text, dose_times text,
  for_person text, family_member_id uuid references public.family_members(id) on delete set null,
  is_private boolean not null default false, remaining_quantity numeric, price numeric, unit text, created_at timestamptz default now());
alter table public.zad_pharmacy_items enable row level security;
create policy zad_pharmacy_items_own on public.zad_pharmacy_items for select to authenticated using (user_id = auth.uid());
grant select on public.zad_pharmacy_items to authenticated;
create table public.app_notifications (id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade, title text, message text, is_read boolean default false,
  dedupe_key text, created_at timestamptz default now());
create unique index app_notifications_user_dedupe_key on public.app_notifications (user_id, dedupe_key);
