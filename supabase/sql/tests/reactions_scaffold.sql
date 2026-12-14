-- خطة ٣.٢: جداول مبسطة. بعد events_ledger_scaffold.sql وقبل 20261232070000_reactions.sql. قاعدة سكراتش بس.
\set ON_ERROR_STOP on
insert into auth.users values ('33333333-3333-3333-3333-333333333333');
insert into public.zad_users values ('33333333-3333-3333-3333-333333333333', 'ابن');
create table public.family_chores (id uuid primary key default gen_random_uuid(), family_id uuid, title text, is_completed boolean default false, completed_by uuid);
create table public.family_members (id uuid primary key default gen_random_uuid(), family_id uuid, user_id uuid, role text);
create table public.app_notifications (id uuid primary key default gen_random_uuid(), user_id uuid not null, title text not null, message text not null);
