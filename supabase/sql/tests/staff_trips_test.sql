-- 2.6: staff and trips. a = admin of fam, b = member, d = driver (staff, NOT a member), e = a second driver, o = stranger with fam3.
-- Runs after the rls_matrix chain (scratch, view_rpcs, visibility_matrix, rls_matrix scaffolds + migrations) + 20261232140000. Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
\set QUIET 1
create or replace function pg_temp.u(x text) returns uuid language sql immutable as $$ select md5('staff-trips-' || x)::uuid $$;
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


insert into auth.users select pg_temp.u(v) from unnest(array['a', 'b', 'd', 'e', 'o']) v;
insert into public.family_groups (id) values (pg_temp.u('fam')), (pg_temp.u('fam3'));
insert into public.family_members (family_id, user_id, role) values
  (pg_temp.u('fam'), pg_temp.u('a'), 'admin'), (pg_temp.u('fam'), pg_temp.u('b'), 'member'), (pg_temp.u('fam3'), pg_temp.u('o'), 'admin');
insert into public.zad_transactions (user_id, amount) select pg_temp.u(v), 10 from unnest(array['a', 'b', 'o']) v;
insert into public.zad_debts (user_id, remaining_balance) select pg_temp.u(v), 5 from unnest(array['a', 'b']) v;
insert into public.zad_inventory (user_id, item_name, quantity) select pg_temp.u(v), 'x', 1 from unnest(array['a', 'b']) v;
insert into public.zad_pharmacy_doses (user_id, status) select pg_temp.u(v), 'taken' from unnest(array['a', 'b']) v;
insert into public.family_messages (family_id, sender_id, message) values (pg_temp.u('fam'), pg_temp.u('a'), 'hi');
\set QUIET 0

create or replace function pg_temp.n(t text) returns bigint language plpgsql as $f$
declare n bigint; begin execute format('select count(*) from public.%I', t) into n; return n; end $f$;
create or replace function pg_temp.call(q text) returns jsonb language plpgsql as $f$
declare r jsonb; begin execute q into r; return r; end $f$;
grant execute on function pg_temp.n(text), pg_temp.call(text) to anon, authenticated, service_role;

-- invite: admin only.
select pg_temp.who('b');
select pg_temp.check((public.zad_staff_invite(pg_temp.u('fam')))->>'reason' = 'not_admin', 'a plain member cannot invite staff');
select pg_temp.who('o');
select pg_temp.check((public.zad_staff_invite(pg_temp.u('fam')))->>'reason' = 'not_admin', 'an admin of another house cannot invite staff here');
select pg_temp.who('a');
select pg_temp.check((public.zad_staff_invite(pg_temp.u('fam'), 'pilot'))->>'reason' = 'bad_kind', 'unknown kind refused');
select set_config('t.inv', public.zad_staff_invite(pg_temp.u('fam'), 'driver', 'Ali')::text, false);
select pg_temp.check((current_setting('t.inv')::jsonb->>'ok')::boolean, 'admin invites a driver');
select pg_temp.check((select count(*) from public.zad_household_staff) = 1 and (select claim_code is not null from public.zad_household_staff), 'admin sees the staff row and the code');
select pg_temp.check((public.zad_trip_add((current_setting('t.inv')::jsonb->>'staff_id')::uuid, 'school'))->>'reason' = 'staff_not_claimed', 'no trip before the code is claimed');

-- claim: the member cannot, a wrong code cannot, the driver can once.
select pg_temp.who('b');
select pg_temp.check((public.zad_staff_claim((current_setting('t.inv')::jsonb->>'code')))->>'reason' = 'already_member', 'a member cannot claim');
select pg_temp.who('d');
select pg_temp.check((public.zad_staff_claim('NOPE'))->>'reason' = 'bad_code', 'wrong code refused');
select pg_temp.check((public.zad_staff_claim((current_setting('t.inv')::jsonb->>'code')))->>'ok' = 'true', 'driver claims');
select pg_temp.who('e');
select pg_temp.check((public.zad_staff_claim((current_setting('t.inv')::jsonb->>'code')))->>'reason' = 'bad_code', 'a code works once');

-- trips: admin assigns two, to d and (second driver) e.
select pg_temp.who('a');
select set_config('t.inv2', public.zad_staff_invite(pg_temp.u('fam'), 'driver', 'Omar')::text, false);
select pg_temp.who('e');
select public.zad_staff_claim((current_setting('t.inv2')::jsonb->>'code'));
select pg_temp.who('a');
select set_config('t.school', public.zad_trip_add((current_setting('t.inv')::jsonb->>'staff_id')::uuid, 'school', 'Gate 2', now())::text, false);
select pg_temp.check((current_setting('t.school')::jsonb->>'ok')::boolean, 'trip for d');
select pg_temp.check((public.zad_trip_add((current_setting('t.inv2')::jsonb->>'staff_id')::uuid, 'airport'))->>'ok' = 'true', 'trip for e');
select pg_temp.check((public.zad_trip_add((current_setting('t.inv')::jsonb->>'staff_id')::uuid, '   '))->>'reason' = 'title_invalid', 'blank title refused');
select pg_temp.check(pg_temp.n('zad_trips') = 2 and pg_temp.n('zad_household_staff') = 2, 'admin sees every trip and staff row of his house');
select pg_temp.who('b');
select pg_temp.check((public.zad_trip_add((current_setting('t.inv')::jsonb->>'staff_id')::uuid, 'x'))->>'reason' = 'not_admin', 'a member cannot assign trips');
select pg_temp.check(pg_temp.n('zad_trips') = 0 and pg_temp.n('zad_household_staff') = 0, 'a plain member sees no trips and no staff rows');
select pg_temp.who('o');
select pg_temp.check(pg_temp.n('zad_trips') = 0 and pg_temp.n('zad_household_staff') = 0, 'a stranger sees nothing');
select pg_temp.check((public.zad_trip_add((current_setting('t.inv')::jsonb->>'staff_id')::uuid, 'x'))->>'reason' = 'not_admin', 'a stranger admin cannot assign here');

-- the driver sees only his trip, and nothing else of the house.
select pg_temp.who('d');
select pg_temp.check(pg_temp.n('zad_trips') = 1 and (select title from public.zad_trips) = 'school', 'the driver sees only his own trip');
select pg_temp.check(pg_temp.n('zad_household_staff') = 1 and (select claim_code is null from public.zad_household_staff), 'the driver sees only his own staff row, no code');
select pg_temp.check(pg_temp.n('zad_transactions') = 0, 'the driver cannot read money');
select pg_temp.check(pg_temp.n('zad_debts') = 0, 'the driver cannot read debts');
select pg_temp.check(pg_temp.n('zad_inventory') = 0, 'the driver cannot read the household inventory');
select pg_temp.check(pg_temp.n('zad_pharmacy_doses') = 0, 'the driver cannot read doses (health)');
select pg_temp.check(pg_temp.n('family_messages') = 0, 'the driver cannot read family chat');
select pg_temp.check(pg_temp.n('family_members') = 0, 'the driver is not in, and cannot list, the household');
do $$ begin
  if to_regclass('public.zad_memory') is not null then
    if (select count(*) from public.zad_memory) <> 0 then raise exception 'FAIL: the driver reads memory'; end if;
  end if;
  begin insert into public.zad_trips (family_id, staff_id, title) values (pg_temp.u('fam'), gen_random_uuid(), 'mine');
    raise exception 'FAIL: the driver inserted a trip';
  exception when insufficient_privilege then null; end;
  begin update public.zad_trips set title = 'hacked';
    raise exception 'FAIL: the driver updated a trip';
  exception when insufficient_privilege then null; end;
  begin delete from public.zad_household_staff;
    raise exception 'FAIL: the driver deleted staff rows';
  exception when insufficient_privilege then null; end;
end $$;
select pg_temp.check((public.zad_trip_add((select staff_id from public.zad_trips), 'x'))->>'reason' = 'not_admin', 'the driver cannot assign trips');
select pg_temp.check((public.zad_staff_invite(pg_temp.u('fam')))->>'reason' = 'not_admin', 'the driver cannot invite staff');
select pg_temp.check((public.zad_trip_set_status((select id from public.zad_trips), 'cancelled'))->>'reason' = 'not_allowed', 'the driver cannot cancel');
select pg_temp.check((public.zad_trip_set_status((select id from public.zad_trips), 'done'))->>'ok' = 'true', 'the driver marks his trip done');
select pg_temp.who('e');
select pg_temp.check((public.zad_trip_set_status((current_setting('t.school')::jsonb->>'trip_id')::uuid, 'done'))->>'reason' = 'not_allowed', 'the other driver cannot touch it');
select pg_temp.who('svc');
select pg_temp.check((select status from public.zad_trips where title = 'school') = 'done', 'status persisted');

-- removing staff takes his trips; he then sees nothing.
select pg_temp.who('a');
select pg_temp.check((public.zad_staff_remove((current_setting('t.inv')::jsonb->>'staff_id')::uuid))->>'ok' = 'true', 'admin removes the driver');
select pg_temp.who('d');
select pg_temp.check(pg_temp.n('zad_trips') = 0 and pg_temp.n('zad_household_staff') = 0, 'a removed driver sees nothing');
