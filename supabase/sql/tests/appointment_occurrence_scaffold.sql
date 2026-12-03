-- Scratch shape for appointment_occurrence_test.sql (E29-2), after the appointments door chain: the columns
-- 20261202230000 reads that commit_intent_scaffold trims. Two rows exist before the migration to prove the back-fill.
\set ON_ERROR_STOP on
alter table public.family_members add column id uuid not null default gen_random_uuid() primary key;
alter table public.family_members add column alias text;
create table public.zad_voice_moments (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, moment text not null,
  facts jsonb not null default '{}'::jsonb, dedupe_key text not null, unique (user_id, dedupe_key));

insert into auth.users values ('e1111111-0000-0000-0000-000000000001'), ('e1111111-0000-0000-0000-000000000002');
insert into public.family_members (id, family_id, user_id, alias) values
  ('e2000000-0000-0000-0000-000000000001', 'ef000000-0000-0000-0000-000000000001', 'e1111111-0000-0000-0000-000000000001', 'ماما'),
  ('e2000000-0000-0000-0000-000000000002', 'ef000000-0000-0000-0000-000000000001', null, 'يوسف'),
  ('e2000000-0000-0000-0000-000000000003', 'ef000000-0000-0000-0000-000000000001', null, 'سلمى'),
  ('e2000000-0000-0000-0000-000000000004', 'ef000000-0000-0000-0000-000000000001', null, 'سلمى'),
  ('e2000000-0000-0000-0000-000000000009', 'ef000000-0000-0000-0000-000000000002', 'e1111111-0000-0000-0000-000000000002', 'غريب');
insert into public.zad_appointments (id, user_id, title, starts_at, for_person) values
  ('e3000000-0000-0000-0000-000000000001', 'e1111111-0000-0000-0000-000000000001', 'مطابق', now() + interval '1 day', ' يوسف '),
  ('e3000000-0000-0000-0000-000000000002', 'e1111111-0000-0000-0000-000000000001', 'مكرر الاسم', now() + interval '1 day', 'سلمى'),
  ('e3000000-0000-0000-0000-000000000003', 'e1111111-0000-0000-0000-000000000001', 'جزء من الاسم', now() + interval '1 day', 'يوس'),
  ('e3000000-0000-0000-0000-000000000004', 'e1111111-0000-0000-0000-000000000001', 'عيلة تانية', now() + interval '1 day', 'غريب');
