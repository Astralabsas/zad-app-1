-- family_members as 20261231870000 reads it, with one family that already exists (the backfill case).
create table public.family_members (
  id uuid primary key default gen_random_uuid(), family_id uuid, user_id uuid, role text default 'member',
  alias text, member_kind text, birth_year int, last_seen_at timestamptz);
insert into auth.users values ('33333333-3333-3333-3333-333333333333');
insert into public.zad_users values ('33333333-3333-3333-3333-333333333333', 'سلمى');
insert into public.family_members (id, family_id, user_id, role, alias, member_kind, birth_year) values
  ('aaaaaaaa-0000-0000-0000-000000000001', 'ffffffff-0000-0000-0000-000000000000', '11111111-1111-1111-1111-111111111111', 'admin', 'بابا', 'parent', 1985),
  ('aaaaaaaa-0000-0000-0000-000000000002', 'ffffffff-0000-0000-0000-000000000000', '22222222-2222-2222-2222-222222222222', 'member', 'كريم', 'child', 1995),
  ('aaaaaaaa-0000-0000-0000-000000000003', 'ffffffff-0000-0000-0000-000000000000', '33333333-3333-3333-3333-333333333333', 'child', 'سلمى', 'child', 2016);
-- Supabase grants select by default; the scratch database does not.
grant select on public.zad_household_members to authenticated;
