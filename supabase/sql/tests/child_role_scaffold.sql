-- After scratch_scaffold and 20260921130000: what 20261233280000 needs, and a switch turned on before the role followed it.
alter table public.family_members add column if not exists member_kind text, add column if not exists birth_year integer;
create table if not exists public.zad_household_members (id uuid primary key default gen_random_uuid(), linked_user_id uuid, kind text, archived_at timestamptz);
