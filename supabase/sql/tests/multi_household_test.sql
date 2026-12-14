-- 2.7: a person in more than one household. The son (s) is a child in his parents' house (fam) and the admin of his own (fam2).
-- Runs after the rls_matrix chain (scratch, view_rpcs, visibility_matrix, rls_matrix scaffolds + migrations) + 20261232060000. Scratch only.
\set ON_ERROR_STOP on
update public.zad_server_flags set enabled = true where key = 'multi_household';
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
\set QUIET 1
create or replace function pg_temp.u(x text) returns uuid language sql immutable as $$ select md5('multi-house-' || x)::uuid $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p text) returns void language plpgsql as $$
begin
  reset role;
  if p = 'svc' then perform set_config('request.jwt.claims', '{"role":"service_role"}', false); set role service_role;
  else perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.u(p), 'role', 'authenticated')::text, false);
       perform set_config('request.jwt.claim.sub', pg_temp.u(p)::text, false); set role authenticated;
  end if;
end $$;
create or replace function pg_temp.seen(t text, col text, owner text) returns bigint language plpgsql as $$
declare n bigint;
begin execute format('select count(*) from public.%I where %I = %L', t, col, pg_temp.u(owner)) into n; return n; end $$;
create or replace function pg_temp.msgs(fam text) returns bigint language sql as $$
  select count(*) from public.family_messages where family_id = pg_temp.u(fam) $$;
grant execute on function pg_temp.u(text), pg_temp.check(boolean, text), pg_temp.who(text), pg_temp.seen(text, text, text), pg_temp.msgs(text)
  to anon, authenticated, service_role;

-- a, b = parents (admin, member) of fam; s = the son; x = another adult in the son's own house fam2; o = a stranger with fam3.
insert into auth.users select pg_temp.u(v) from unnest(array['a', 'b', 's', 'x', 'o']) v;
insert into public.family_groups (id) values (pg_temp.u('fam')), (pg_temp.u('fam2')), (pg_temp.u('fam3'));
insert into public.family_members (family_id, user_id, role) values
  (pg_temp.u('fam'), pg_temp.u('a'), 'admin'), (pg_temp.u('fam'), pg_temp.u('b'), 'member'), (pg_temp.u('fam'), pg_temp.u('s'), 'child'),
  (pg_temp.u('fam2'), pg_temp.u('s'), 'admin'), (pg_temp.u('fam2'), pg_temp.u('x'), 'member'), (pg_temp.u('fam3'), pg_temp.u('o'), 'admin');
insert into public.zad_transactions (user_id, amount) select pg_temp.u(v), 10 from unnest(array['a', 's', 'x', 'o']) v;
insert into public.family_messages (family_id, sender_id, message) values
  (pg_temp.u('fam'), pg_temp.u('a'), 'hi'), (pg_temp.u('fam2'), pg_temp.u('x'), 'hi'), (pg_temp.u('fam3'), pg_temp.u('o'), 'hi');
\set QUIET 0

-- membership: the first is home, the second is not, one home per user, no duplicate pair, the old one-family index is gone.
select pg_temp.check((select count(*) from public.family_members where user_id = pg_temp.u('s')) = 2, 'son has two memberships');
select pg_temp.check((select family_id from public.family_members where user_id = pg_temp.u('s') and is_home) = pg_temp.u('fam'), 'the first one is home');
select pg_temp.check((select count(*) from public.family_members where user_id = pg_temp.u('s') and is_home) = 1, 'exactly one home');
select pg_temp.check(not exists (select 1 from pg_indexes where indexname = 'family_members_one_family_per_user'), 'one-family index gone');
do $$ begin
  begin insert into public.family_members (family_id, user_id, role) values (pg_temp.u('fam'), pg_temp.u('s'), 'member');
    raise exception 'FAIL: duplicate membership allowed';
  exception when unique_violation then null; end;
end $$;
select pg_temp.check(public.zad_active_family_id(pg_temp.u('s')) = pg_temp.u('fam'), 'active family = home');
select pg_temp.check(public.zad_active_family_id(pg_temp.u('a')) = pg_temp.u('fam'), 'one-family user: unchanged');

-- who sees what, per role in that family.
select pg_temp.who('a');
select pg_temp.check(pg_temp.seen('zad_transactions', 'user_id', 's') = 1, 'parent admin reads the son''s spending (child in fam)');
select pg_temp.check(pg_temp.msgs('fam') = 1 and pg_temp.msgs('fam2') = 0 and pg_temp.msgs('fam3') = 0, 'parent sees only fam shared data');
select pg_temp.who('x');
select pg_temp.check(pg_temp.seen('zad_transactions', 'user_id', 's') = 0, 'adult of the son''s own house cannot read his spending (admin there)');
select pg_temp.check(pg_temp.msgs('fam') = 0 and pg_temp.msgs('fam2') = 1, 'fam2 member sees fam2 only');
select pg_temp.who('o');
select pg_temp.check(pg_temp.seen('zad_transactions', 'user_id', 's') = 0 and pg_temp.msgs('fam') = 0 and pg_temp.msgs('fam2') = 0, 'stranger sees neither house');
select pg_temp.who('s');
select pg_temp.check(pg_temp.msgs('fam') = 1 and pg_temp.msgs('fam2') = 1 and pg_temp.msgs('fam3') = 0, 'son sees both his houses, not a third');
select pg_temp.check((select count(*) from public.get_my_family_ids()) = 2, 'get_my_family_ids = every membership');
select pg_temp.check(not public.zad_is_family_admin(pg_temp.u('fam')) and public.zad_is_family_admin(pg_temp.u('fam2')), 'son: child in one house, admin in the other');

-- switching the active family.
select pg_temp.check(public.zad_active_family_id() = pg_temp.u('fam'), 'my family = fam before the switch');
select pg_temp.check((public.zad_set_home_family(pg_temp.u('fam2')))->>'ok' = 'true', 'switch to fam2');
select pg_temp.check(public.zad_active_family_id() = pg_temp.u('fam2'), 'my family = fam2 after the switch');
select pg_temp.check((select count(*) from public.family_members where user_id = pg_temp.u('s') and is_home) = 1, 'still exactly one home');
select pg_temp.check((public.zad_set_home_family(pg_temp.u('fam3')))->>'reason' = 'not_a_member', 'cannot make a stranger''s house home');
select pg_temp.check(public.zad_active_family_id() = pg_temp.u('fam2'), 'a refused switch changes nothing');
select pg_temp.who('o');
select pg_temp.check(public.zad_active_family_id(pg_temp.u('s')) is null, 'a client cannot look up another person''s home');

-- the son starts a third house; the first stays home.
select pg_temp.who('a');
select pg_temp.check((public.zad_create_family('بيتي'))->>'ok' = 'true', 'a member of a family can create another');
select pg_temp.check(public.zad_active_family_id() = pg_temp.u('fam'), 'creating a second house does not move home');
select pg_temp.check((select count(*) from public.family_members where user_id = pg_temp.u('a')) = 2, 'two memberships after create');

-- leaving the home house promotes the other.
reset role;
select pg_temp.who('svc');
delete from public.family_members where user_id = pg_temp.u('s') and family_id = pg_temp.u('fam2');
select pg_temp.check((select family_id from public.family_members where user_id = pg_temp.u('s') and is_home) = pg_temp.u('fam'), 'home promoted after leaving the home house');
reset role;

-- no "my family = any row" lookup is left.
select pg_temp.check(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prosrc ~* 'family_members( [a-z]+)? where [a-z_.]*user_id = [a-z_.]+(\(\))? limit 1'), 'no unordered limit 1 family lookup left');
-- a client cannot write is_home directly, and with the flag off the old refusal stays.
select pg_temp.who('s');
do $$ declare n int; begin
  begin update public.family_members set is_home = not is_home where user_id = pg_temp.u('s'); get diagnostics n = row_count;
    raise exception 'FAIL: client wrote is_home (% rows, user %)', n, current_user;
  exception when insufficient_privilege then null; end;
end $$;
reset role;
update public.zad_server_flags set enabled = false where key = 'multi_household';
select pg_temp.who('b');
select pg_temp.check((public.zad_create_family('x'))->>'reason' = 'already_in_family', 'flag off: a second house is refused');
reset role;
select 'multi_household: all checks passed';
