-- 8.9: the family vault. Adults of the family read and write; a child, an outsider and anon get nothing; the switch
-- (off by default) closes it for everyone; the account purge and the family's deletion take the rows.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000a2'),
  ('00000000-0000-0000-0000-0000000000a3'), ('00000000-0000-0000-0000-0000000000a4');
insert into public.family_groups (id) values ('00000000-0000-0000-0000-0000000000f1'), ('00000000-0000-0000-0000-0000000000f2');
insert into public.family_members (user_id, family_id, role) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f1', 'admin'),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000f1', 'member'),
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000f1', 'child'),
  ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000f2', 'admin');

do $$ begin assert not (select enabled from public.zad_server_flags where key = 'family_vault'), 'off by default'; end $$;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
do $$
begin
  begin
    insert into public.zad_vault_keys (family_id, wrapped_key, wrap_nonce, salt, kdf_memory_kb, kdf_iterations, kdf_parallelism)
      values ('00000000-0000-0000-0000-0000000000f1', repeat('A', 60), repeat('B', 32), repeat('C', 24), 19456, 2, 1);
    raise exception 'wrote while the switch was off';
  exception when insufficient_privilege or check_violation then null; end;
end $$;

reset role;
update public.zad_server_flags set enabled = true where key = 'family_vault';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
insert into public.zad_vault_keys (family_id, wrapped_key, wrap_nonce, salt, kdf_memory_kb, kdf_iterations, kdf_parallelism)
  values ('00000000-0000-0000-0000-0000000000f1', repeat('A', 60), repeat('B', 32), repeat('C', 24), 19456, 2, 1);
insert into public.zad_vault_items (id, family_id, ct, nonce)
  values ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000f1', repeat('A', 80), repeat('B', 32));
do $$
declare n int;
begin
  assert (select count(*) from public.zad_vault_items) = 1, 'the adult reads';
  update public.zad_vault_items set ct = repeat('D', 80); get diagnostics n = row_count; assert n = 1, 'and changes';
  begin
    insert into public.zad_vault_items (id, family_id, ct, nonce)
      values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000f2', repeat('A', 80), repeat('B', 32));
    raise exception 'wrote into another family';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.zad_vault_items (id, family_id, ct, nonce)
      values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000f1', 'plain words with spaces, not ciphertext ...', repeat('B', 32));
    raise exception 'plain text was accepted';
  exception when check_violation then null; end;
end $$;

-- the second adult of the family
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2"}', false);
do $$
declare n int;
begin
  assert (select count(*) from public.zad_vault_keys) = 1, 'the second adult reads the wrapped key';
  assert (select count(*) from public.zad_vault_items) = 1, 'and the items';
  update public.zad_vault_keys set updated_at = now(); get diagnostics n = row_count; assert n = 1, 'and can wrap it anew';
  delete from public.zad_vault_items; get diagnostics n = row_count; assert n = 1, 'and remove an item';
end $$;
reset role;
insert into public.zad_vault_items (id, family_id, ct, nonce)
  values ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000f1', repeat('A', 80), repeat('B', 32))
  on conflict (id) do nothing;

-- the child of the same family
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3"}', false);
do $$
declare n int;
begin
  assert (select count(*) from public.zad_vault_keys) = 0, 'a child reads no key';
  assert (select count(*) from public.zad_vault_items) = 0, 'and no item';
  update public.zad_vault_items set ct = repeat('E', 80); get diagnostics n = row_count; assert n = 0, 'changes nothing';
  delete from public.zad_vault_items; get diagnostics n = row_count; assert n = 0, 'removes nothing';
  begin
    insert into public.zad_vault_items (id, family_id, ct, nonce)
      values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000f1', repeat('A', 80), repeat('B', 32));
    raise exception 'a child wrote';
  exception when insufficient_privilege then null; end;
end $$;

-- an adult of another family
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4"}', false);
do $$ begin
  assert (select count(*) from public.zad_vault_items) = 0, 'an outsider reads nothing';
  assert (select count(*) from public.zad_vault_keys) = 0, 'not the key either';
end $$;

-- anon
reset role;
set role anon;
select set_config('request.jwt.claims', '', false);
do $$ begin
  begin perform count(*) from public.zad_vault_items; raise exception 'anon read the table';
  exception when insufficient_privilege then null; end;
end $$;

-- the switch closes it for everyone again
reset role;
update public.zad_server_flags set enabled = false where key = 'family_vault';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1"}', false);
do $$ begin assert (select count(*) from public.zad_vault_items) = 0, 'switched off: nothing is readable'; end $$;

-- the family's deletion takes the rows
reset role;
do $$ begin
  delete from public.family_groups where id = '00000000-0000-0000-0000-0000000000f1';
  assert (select count(*) from public.zad_vault_items) = 0 and (select count(*) from public.zad_vault_keys) = 0, 'gone with the family';
end $$;
