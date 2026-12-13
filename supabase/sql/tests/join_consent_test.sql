-- 2.4: joining needs consent. Code join -> request; admin approves -> member (kind child -> role child);
-- personal token -> member at once with its kind; two tokens go to the right people (R9).
\set ON_ERROR_STOP on
do $$
declare
  adm uuid := '11111111-1111-1111-1111-111111111111';
  u1 uuid := '22222222-2222-2222-2222-222222222222';
  u2 uuid := '33333333-3333-3333-3333-333333333333';
  u3 uuid := '44444444-4444-4444-4444-444444444444';
  u4 uuid := '55555555-5555-5555-5555-555555555555';
  fam uuid := 'ffffffff-0000-0000-0000-000000000000';
  r jsonb; t1 text; t2 text; req uuid; n int; m record;
begin
  insert into auth.users values (adm), (u1), (u2), (u3), (u4);
  insert into public.zad_users values (u1, 'سلمى');
  insert into public.family_groups values (fam, 'ZAD-ABCDEF1234', adm);
  insert into public.family_members (family_id, user_id, role, alias) values (fam, adm, 'admin', 'بابا');

  -- 1. family code -> request, not a member; admin notified; asking twice is one request.
  perform set_config('request.jwt.claim.sub', u1::text, true);
  r := zad_join_family('abcdef1234', null);
  if r->>'ok' <> 'true' or (r->>'pending')::boolean is not true then raise exception 'code join: %', r; end if;
  req := (r->>'request_id')::uuid;
  if exists (select 1 from family_members where user_id = u1) then raise exception 'became member without consent'; end if;
  r := zad_join_family('ZAD-ABCDEF1234', null);
  select count(*) into n from family_join_requests where user_id = u1; if n <> 1 then raise exception 'dup requests %', n; end if;
  select count(*) into n from app_notifications where user_id = adm and source = 'family_join'; if n <> 1 then raise exception 'notif %', n; end if;

  -- a non-admin cannot decide.
  r := zad_family_join_decide(req, true, null);
  if r->>'reason' <> 'not_an_admin' then raise exception 'non-admin decided: %', r; end if;

  -- 2. admin approves as child -> role child, name falls back to the account name.
  perform set_config('request.jwt.claim.sub', adm::text, true);
  r := zad_family_join_decide(req, true, 'child');
  if r->>'ok' <> 'true' then raise exception 'approve: %', r; end if;
  select * into m from family_members where user_id = u1;
  if m.role <> 'child' or m.member_kind <> 'child' or m.alias <> 'سلمى' then raise exception 'row: %', row_to_json(m); end if;
  r := zad_family_join_decide(req, true, null);
  if r->>'reason' <> 'already_decided' then raise exception 'twice: %', r; end if;

  -- 3. reject -> no member.
  perform set_config('request.jwt.claim.sub', u2::text, true);
  r := zad_join_family('ZAD-ABCDEF1234', 'سعد');
  perform set_config('request.jwt.claim.sub', adm::text, true);
  r := zad_family_join_decide((select id from family_join_requests where user_id = u2), false, null);
  if r->>'ok' <> 'true' or exists (select 1 from family_members where user_id = u2) then raise exception 'reject: %', r; end if;

  -- 4. personal tokens (R9): two open invites, each goes to its own person with its own kind/year.
  r := zad_family_invite_prepare(fam, 'spouse', 1990); t1 := r->>'token';
  r := zad_family_invite_prepare(fam, 'child', null);  t2 := r->>'token';
  if t1 !~ '^ZAD-[A-Z2-9]{4}-[A-Z2-9]{2}$' or t1 = t2 then raise exception 'tokens % %', t1, t2; end if;
  perform set_config('request.jwt.claim.sub', u3::text, true);
  r := zad_join_family(t2, 'ولد');
  if r->>'ok' <> 'true' or r ? 'pending' then raise exception 'token2: %', r; end if;
  select * into m from family_members where user_id = u3;
  if m.member_kind <> 'child' or m.role <> 'child' or m.invited_by <> adm then raise exception 'u3: %', row_to_json(m); end if;
  perform set_config('request.jwt.claim.sub', u4::text, true);
  r := zad_join_family(lower(t1), null);
  select * into m from family_members where user_id = u4;
  if m.member_kind <> 'spouse' or m.birth_year <> 1990 or m.role <> 'member' then raise exception 'u4: %', row_to_json(m); end if;
  -- a used token is dead; a bare insert takes no invite.
  select count(*) into n from family_pending_invites where used_at is null; if n <> 0 then raise exception 'unused %', n; end if;
  insert into family_pending_invites (family_id, invited_by, token) values (fam, adm, 'ZAD-TEST-ZZ');
  insert into family_members (family_id, user_id, role) values (fam, gen_random_uuid(), 'member');
  select count(*) into n from family_pending_invites where used_at is null; if n <> 1 then raise exception 'trigger ate an invite'; end if;

  -- minor by birth year -> role child even when the kind is not child.
  perform set_config('request.jwt.claim.sub', adm::text, true);
  r := zad_family_invite_prepare(fam, 'relative', extract(year from now())::int - 10);
  insert into auth.users values ('66666666-6666-6666-6666-666666666666');
  perform set_config('request.jwt.claim.sub', '66666666-6666-6666-6666-666666666666', true);
  r := zad_join_family(r->>'token', null);
  if (select role from family_members where user_id = '66666666-6666-6666-6666-666666666666') <> 'child' then raise exception 'minor by year'; end if;
end $$;
