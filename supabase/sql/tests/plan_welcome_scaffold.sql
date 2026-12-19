-- On top of scratch_scaffold: the plan tables 20261233100000 reads. Scratch only.
\set ON_ERROR_STOP on
create table public.zad_tiers (tier text primary key, chat_monthly int, sort_order int);
insert into public.zad_tiers values ('free', 20, 0), ('starter', 300, 1), ('plus', 1000, 2), ('pro', 2500, 3);
create table public.zad_entitlements (user_id uuid primary key, tier text default 'free', tier_expires_at timestamptz);
alter table public.zad_users add column if not exists ui_language text;
alter table public.app_notifications add column if not exists bot_push boolean not null default false, add column if not exists dedupe_key text;
create unique index on public.app_notifications (user_id, dedupe_key);
