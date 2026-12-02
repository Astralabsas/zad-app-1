-- E27c: اللي 20261202010000 محتاجاه فوق scratch_scaffold.sql + 20260921130000 + 20261122160000.
-- الأشكال اتقاست على الحي (information_schema، SELECT بس) ٢٠٢٦-١٢-٠٢: family_chores (assigned_to/title/family_id/is_completed
-- NOT NULL + أعمدة الإكمال)، agent_actions (+trace_id)، family_members.avatar_emoji. zad_is_minor_user/zad_i_am_minor نسخة
-- مصغّرة من 20261128190000 (بتقرا family_members.role = 'child' بس). zad_round_mark مش موجودة هنا عن قصد: التراجع بيبلع غيابها.
\set ON_ERROR_STOP on

alter table public.family_members add column if not exists avatar_emoji text;
alter table public.family_chores
  add column if not exists completed_at timestamptz,
  add column if not exists completed_by uuid,
  add column if not exists reward_paid numeric,
  add column if not exists reward_paid_to uuid;
alter table public.family_chores alter column family_id set not null;
alter table public.family_chores alter column assigned_to set not null;
alter table public.family_chores alter column title set not null;
alter table public.family_chores alter column is_completed set not null;
alter table public.family_chores alter column is_completed set default false;

create table public.agent_actions (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, run_id uuid,
  source text not null default 'app_chat' check (source in ('app_chat','telegram','confirm','daily','event')),
  tool_name text not null, input jsonb not null default '{}'::jsonb, target_table text, target_id uuid,
  previous_state jsonb, new_state jsonb, status text not null default 'applied' check (status in ('applied','rejected','undone')),
  result_summary text, created_at timestamptz not null default now(), undone_at timestamptz,
  seq bigint generated always as identity, trace_id text);
alter table public.agent_actions enable row level security;
-- زي الحي (20260809180000): العميل بيقرا صفوفه بس.
create policy user_reads_own_agent_actions on public.agent_actions for select using (auth.uid() = user_id);
create table public.zad_trash (
  id bigserial primary key, table_name text, row_id uuid, user_id uuid, row_data jsonb,
  deleted_at timestamptz default now(), restored_at timestamptz);

create function public.zad_is_minor_user(p_who uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p_who is not null and exists (select 1 from public.family_members where user_id = p_who and role = 'child'); $$;
create function public.zad_i_am_minor() returns boolean language sql stable as $$ select public.zad_is_minor_user(auth.uid()); $$;

-- F: بابا (admin)، سارة (member)، حمزة (child)، عمو (member، مدعو من حد مجهول). G: عيلة تانية فيها غريب.
insert into public.family_groups (id, invite_code) values
  ('f0000000-0000-0000-0000-00000000000f', 'ZAD-AAAAAAAAAA'), ('f0000000-0000-0000-0000-0000000000a0', 'ZAD-BBBBBBBBBB');
insert into public.family_members (id, family_id, user_id, role, alias) values
  ('a0000000-0000-0000-0000-0000000000a1', 'f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000a1', 'admin', 'بابا'),
  ('b0000000-0000-0000-0000-0000000000b1', 'f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000b1', 'member', 'سارة'),
  ('c0000000-0000-0000-0000-0000000000c1', 'f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000c1', 'child', 'حمزة'),
  ('e0000000-0000-0000-0000-0000000000e1', 'f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000e1', 'member', 'عمو'),
  ('d0000000-0000-0000-0000-0000000000d1', 'f0000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-0000000000d1', 'admin', 'غريب');
