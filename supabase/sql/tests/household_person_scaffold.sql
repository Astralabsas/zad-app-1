-- Scratch shape for household_person_test.sql, after family_buttons_scaffold + the door chain: the family_members columns
-- 20261231870000_family_persons reads. Never against live.
\set ON_ERROR_STOP on
alter table public.family_members add column if not exists member_kind text;
alter table public.family_members add column if not exists birth_year int;
alter table public.family_members add column if not exists avatar_emoji text;
