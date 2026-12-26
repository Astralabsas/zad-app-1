-- After 20261233280000: a father (admin), and two sons the father switched to Child Mode while their role stayed 'member'.
insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000b1'), ('00000000-0000-0000-0000-0000000000c1') on conflict do nothing;
insert into public.family_groups (id, invite_code) values ('00000000-0000-0000-0000-00000000f001', 'F') on conflict do nothing;
insert into public.family_members (id, family_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000a1', 'admin'),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000b1', 'member'),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000c1', 'member');
update public.family_members set child_mode = true where id = '00000000-0000-0000-0000-0000000000b2';
