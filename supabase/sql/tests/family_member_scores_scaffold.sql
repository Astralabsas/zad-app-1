-- E27b: اللي 20261202020000 محتاجاه فوق family_responsibility_scaffold.sql (الأشكال من الحي: family_members.balance/savings_goal،
-- family_tasbiha من 20260912220000، zad_users.name).
\set ON_ERROR_STOP on

alter table public.zad_users add column if not exists name text;
create table public.family_tasbiha (
  id uuid primary key default gen_random_uuid(),
  family_id uuid references public.family_groups(id) on delete cascade,
  user_id uuid not null,
  score integer default 0,
  total_clicks integer default 0);
