-- 2.7: a member of one family joins a second one through the consent flow; the first stays home. join_consent chain + 20261232060000.
\set ON_ERROR_STOP on
update public.zad_server_flags set enabled = true where key = 'multi_household';
do $$
declare
  adm1 uuid := '11111111-1111-1111-1111-111111111111';
  adm2 uuid := '22222222-2222-2222-2222-222222222222';
  son uuid := '33333333-3333-3333-3333-333333333333';
  f1 uuid := 'f1111111-0000-0000-0000-000000000000';
  f2 uuid := 'f2222222-0000-0000-0000-000000000000';
  r jsonb; req uuid; n int;
begin
  insert into auth.users values (adm1), (adm2), (son);
  insert into public.family_groups values (f1, 'ZAD-AAAAAAAAAA', adm1), (f2, 'ZAD-BBBBBBBBBB', adm2);
  insert into public.family_members (family_id, user_id, role, alias) values
    (f1, adm1, 'admin', 'بابا'), (f2, adm2, 'admin', 'حماه'), (f1, son, 'child', 'الابن');

  perform set_config('request.jwt.claim.sub', son::text, true);
  r := zad_join_family('ZAD-BBBBBBBBBB', null);
  if r->>'ok' <> 'true' or (r->>'pending')::boolean is not true then raise exception 'second house join: %', r; end if;
  req := (r->>'request_id')::uuid;
  r := zad_join_family('ZAD-AAAAAAAAAA', null);
  if (r->>'already')::boolean is not true then raise exception 'own house again: %', r; end if;

  perform set_config('request.jwt.claim.sub', adm2::text, true);
  r := zad_family_join_decide(req, true, null);
  if r->>'ok' <> 'true' then raise exception 'approve into the second house: %', r; end if;
  r := zad_family_join_decide(req, true, null);
  if r->>'reason' <> 'already_decided' then raise exception 'twice: %', r; end if;

  select count(*) into n from family_members where user_id = son; if n <> 2 then raise exception 'memberships %', n; end if;
  select count(*) into n from family_members where user_id = son and is_home and family_id = f1;
  if n <> 1 then raise exception 'home moved'; end if;
  raise notice 'multi_household_join: all checks passed';
end $$;
