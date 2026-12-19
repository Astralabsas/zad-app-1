-- 9.5: اللي 20261233140000 محتاجه فوق family_responsibility_scaffold.sql: is_home (20261232060000)، وapp_notifications بـbot_push.
\set ON_ERROR_STOP on

alter table public.family_members add column if not exists is_home boolean not null default true;
create table if not exists public.app_notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, title varchar not null,
  message text not null, is_read boolean default false, created_at timestamptz default now());
alter table public.app_notifications add column if not exists bot_push boolean not null default false;
