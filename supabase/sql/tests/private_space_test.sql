-- «حاجتي أنا»: only the owner reads or writes a row; no family head, no anon, no child; export and purge.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000a2'),
  ('00000000-0000-0000-0000-0000000000a3');
insert into public.family_groups (id) values ('00000000-0000-0000-0000-0000000000f1');
insert into public.family_members (user_id, family_id, role) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f1', 'member'),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000f1', 'admin'),
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000f1', 'child');

-- the owner
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
insert into public.zad_private_rows (id, blob) values ('00000000-0000-0000-0000-00000000000b', repeat('A', 60));
do $$
declare n int;
begin
  assert (select count(*) from public.zad_private_rows) = 1, 'owner reads her row';
  update public.zad_private_rows set blob = repeat('B', 60);
  get diagnostics n = row_count; assert n = 1, 'owner changes her row';
  begin
    update public.zad_private_rows set user_id = '00000000-0000-0000-0000-0000000000a2';
    raise exception 'a row was handed to someone else';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.zad_private_rows (id, blob) values (gen_random_uuid(), 'plain words, with spaces, are refused ......');
    raise exception 'plain text was accepted';
  exception when check_violation then null; end;
  assert public.zad_export_my_data() -> 'data' -> 'zad_private_rows' -> 0 ->> 'blob' = repeat('B', 60),
    'the export carries the ciphertext';
end $$;

-- the head of the same family
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2"}', false);
do $$
declare n int;
begin
  assert (select count(*) from public.zad_private_rows) = 0, 'the family head sees nothing';
  update public.zad_private_rows set blob = repeat('C', 60);
  get diagnostics n = row_count; assert n = 0, 'and changes nothing';
  delete from public.zad_private_rows;
  get diagnostics n = row_count; assert n = 0, 'and removes nothing';
  assert not (public.zad_export_my_data() -> 'data') ? 'zad_private_rows', 'nor exports it';
  begin
    insert into public.zad_private_rows (id, user_id, blob)
      values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', repeat('A', 60));
    raise exception 'wrote as someone else';
  exception when insufficient_privilege then null; end;
end $$;

-- a child
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3"}', false);
do $$
begin
  assert not public.zad_private_space_allowed();
  begin
    insert into public.zad_private_rows (id, blob) values (gen_random_uuid(), repeat('A', 60));
    raise exception 'a child wrote';
  exception when insufficient_privilege then null; end;
end $$;

-- anon
reset role;
set role anon;
select set_config('request.jwt.claims', '', false);
do $$
begin
  begin
    perform count(*) from public.zad_private_rows;
    raise exception 'anon read the table';
  exception when insufficient_privilege then null; end;
end $$;

-- account purge ends in delete from auth.users
reset role;
do $$
begin
  assert (select count(*) from public.zad_private_rows where blob = repeat('B', 60)) = 1, 'still the owner''s';
  delete from auth.users where id = '00000000-0000-0000-0000-0000000000a1';
  assert (select count(*) from public.zad_private_rows) = 0, 'gone with the account';
end $$;
