\set ON_ERROR_STOP on
do $$
declare
  a uuid := '11111111-1111-1111-1111-111111111111';
  b uuid := '22222222-2222-2222-2222-222222222222';
  c uuid := '33333333-3333-3333-3333-333333333333';
  n int; r record;
begin
  -- backfill: adults see the two others, the child only itself; every self row is linked.
  select count(*) into n from zad_household_members where synced_from_family and user_id = a and archived_at is null;
  if n <> 2 then raise exception 'adult a: %', n; end if;
  select count(*) into n from zad_household_members where user_id = c;
  if n <> 1 then raise exception 'child account has % rows', n; end if;
  select count(*) into n from zad_household_members where kind = 'self' and family_member_id is not null;
  if n <> 3 then raise exception 'self rows linked: %', n; end if;
  -- relationship «child» is not age; the linked account column stays empty.
  select * into r from zad_household_members where user_id = a and display_name = 'كريم';
  if r.kind <> 'adult' or r.linked_user_id is not null then raise exception 'karim: %', row_to_json(r); end if;
  select * into r from zad_household_members where user_id = a and display_name = 'سلمى';
  if r.kind <> 'child' or r.birth_year <> 2016 then raise exception 'salma: %', row_to_json(r); end if;

  -- idempotent, and a rename follows.
  perform zad_sync_family_persons('ffffffff-0000-0000-0000-000000000000');
  update family_members set alias = 'كيمو' where user_id = b;
  select count(*) into n from zad_household_members;
  if n <> 7 then raise exception 'expected 3 self + 4 synced, got %', n; end if;
  if not exists (select 1 from zad_household_members where user_id = a and display_name = 'كيمو') then raise exception 'rename'; end if;

  -- leaving: the name goes, the row stays archived; the leaver keeps only itself.
  delete from family_members where user_id = b;
  if exists (select 1 from zad_household_members where synced_from_family and display_name = 'كيمو') then raise exception 'name kept'; end if;
  select count(*) into n from zad_household_members where user_id = b and archived_at is null;
  if n <> 1 then raise exception 'leaver rows %', n; end if;
  if not exists (select 1 from zad_household_members where user_id = b and kind = 'self' and display_name <> 'فرد سابق') then
    raise exception 'self row was touched'; end if;
  select count(*) into n from zad_household_members where user_id = a and archived_at is null;
  if n <> 2 then raise exception 'a keeps self + salma, got %', n; end if;

  -- rejoining gets a fresh row.
  insert into family_members (family_id, user_id, role, alias) values ('ffffffff-0000-0000-0000-000000000000', b, 'member', 'كريم');
  select count(*) into n from zad_household_members where user_id = a and archived_at is null;
  if n <> 3 then raise exception 'after rejoin %', n; end if;
end $$;

-- another account cannot read these rows or run the sync.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"33333333-3333-3333-3333-333333333333"}', false);
do $$
declare n int;
begin
  select count(*) into n from public.zad_household_members;
  if n <> 1 then raise exception 'child reads % rows', n; end if;
  begin
    perform public.zad_sync_family_persons('ffffffff-0000-0000-0000-000000000000');
    raise exception 'sync callable by a client';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
