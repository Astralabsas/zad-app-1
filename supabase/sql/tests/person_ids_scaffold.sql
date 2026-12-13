-- Scratch shape for person_ids_test.sql (2.3): the person registry scaffold plus the tables the 2.3 migration adds to. Never against live.
\ir person_registry_scaffold.sql
alter table public.zad_school_timetable add column weekday smallint not null default 1 check (weekday between 0 and 6);
create table public.family_chores (id uuid primary key default gen_random_uuid(), family_id uuid, assigned_to uuid,
  title text, source_kind text, source_ref uuid);
create table public.zad_family_zones (id uuid primary key default gen_random_uuid(), alert_days smallint[] not null default '{0,1,2,3,4}');
