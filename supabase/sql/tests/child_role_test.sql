-- 20261234120000: the role follows Child Mode, whoever writes it. Run after child_role_seed.sql and the migration (twice is fine).
\set ON_ERROR_STOP on
create or replace function pg_temp.is_child(p uuid) returns boolean language sql as $$
  select role = 'child' and child_mode and public.zad_is_minor_user(user_id) from public.family_members where id = p $$;
do $$ begin
  if not pg_temp.is_child('00000000-0000-0000-0000-0000000000b2') then raise exception 'FAIL: a son switched on before is a child by role too'; end if;
  if (select role from public.family_members where id = '00000000-0000-0000-0000-0000000000c2') <> 'member' then raise exception 'FAIL: nobody else changes'; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare c uuid := '00000000-0000-0000-0000-0000000000c2'; a uuid := '00000000-0000-0000-0000-0000000000a2';
begin
  perform public.zad_set_child_mode(c, true);
  if not pg_temp.is_child(c) then raise exception 'FAIL: the switch on makes the role child'; end if;
  update public.family_members set role = 'member' where id = c;
  if not pg_temp.is_child(c) then raise exception 'FAIL: only the switch turns Child Mode off'; end if;
  perform public.zad_set_child_mode(c, false);
  if (select role = 'member' and not child_mode from public.family_members where id = c) is not true or public.zad_is_minor_user('00000000-0000-0000-0000-0000000000c1') then
    raise exception 'FAIL: the switch off gives member back'; end if;
  perform public.zad_set_child_mode(a, true);
  if (select role = 'admin' and child_mode from public.family_members where id = a) is not true then raise exception 'FAIL: an admin keeps the role'; end if;
  perform public.zad_set_child_mode(a, false);
end $$;
\echo child_role: all checks passed
