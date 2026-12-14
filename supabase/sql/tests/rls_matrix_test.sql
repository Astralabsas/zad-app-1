-- 2.5 (R10): the «who sees what» matrix, one assertion per cell, with real roles (set role anon / authenticated / service_role
-- and request.jwt.claims). The cell list is docs/agent/PERMISSIONS_MATRIX.md: keep them in step.
--
--   scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold, rls_matrix_scaffold, then the migrations listed on the
--   rls_matrix line of .github/workflows/edge-functions.yml, then this file. Scratch only.
--
-- People: a = family admin (parent), b and c = other adults, k = child account, o = admin of another family.
-- Verbs per cell: seen(table, column, owner) = rows of that owner this role can read (-1 = no privilege);
-- w(statement) = does the statement change a row (every try is rolled back).
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.u(x text) returns uuid language sql immutable as $$ select md5('rls-matrix-' || x)::uuid $$;
-- «{a}» in a statement becomes the quoted uuid of person a.
create or replace function pg_temp.sub(q text) returns text language plpgsql as $$
declare x text;
begin foreach x in array array['a', 'b', 'c', 'k', 'o', 'fam', 'fam2'] loop
  q := replace(q, '{' || x || '}', quote_literal(pg_temp.u(x)::text) || '::uuid'); end loop; return q; end $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p text) returns void language plpgsql as $$
begin
  reset role;
  if p = 'anon' then perform set_config('request.jwt.claims', '{"role":"anon"}', false); set role anon;
  elsif p = 'svc' then perform set_config('request.jwt.claims', '{"role":"service_role"}', false); set role service_role;
  else perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.u(p), 'role', 'authenticated')::text, false); set role authenticated;
  end if;
end $$;
create or replace function pg_temp.seen(t text, col text, owner text) returns bigint language plpgsql as $$
declare n bigint;
begin
  execute format('select count(*) from public.%I where %I = %L', t, col, pg_temp.u(owner)) into n; return n;
exception when insufficient_privilege then return -1; end $$;
create or replace function pg_temp.w(stmt text) returns boolean language plpgsql as $$
declare n bigint;
begin
  begin
    execute pg_temp.sub(stmt); get diagnostics n = row_count;
    raise exception 'rolled back %', n using errcode = 'P0001';
  exception
    when sqlstate 'P0001' then return n > 0;
    when insufficient_privilege then return false;
  end;
end $$;
grant execute on function pg_temp.u(text), pg_temp.sub(text), pg_temp.check(boolean, text), pg_temp.who(text), pg_temp.seen(text, text, text),
  pg_temp.w(text) to anon, authenticated, service_role;

-- ── data: one row per owner in every table ──
insert into auth.users select pg_temp.u(x) from unnest(array['a', 'b', 'c', 'k', 'o']) x;
insert into public.family_groups (id) values (pg_temp.u('fam')), (pg_temp.u('fam2'));
insert into public.family_members (family_id, user_id, role) values
  (pg_temp.u('fam'), pg_temp.u('a'), 'admin'), (pg_temp.u('fam'), pg_temp.u('b'), 'member'), (pg_temp.u('fam'), pg_temp.u('c'), 'member'),
  (pg_temp.u('fam'), pg_temp.u('k'), 'child'), (pg_temp.u('fam2'), pg_temp.u('o'), 'admin');
insert into public.zad_users (id, monthly_limit) select pg_temp.u(x), 100 from unnest(array['a', 'b', 'k', 'o']) x;
insert into public.zad_transactions (user_id, amount) select pg_temp.u(x), 10 from unnest(array['a', 'b', 'k', 'o']) x;
insert into public.zad_debts (user_id, remaining_balance) select pg_temp.u(x), 10 from unnest(array['a', 'b', 'k', 'o']) x;
insert into public.zad_subscriptions (user_id, amount) select pg_temp.u(x), 10 from unnest(array['a', 'b', 'k', 'o']) x;
insert into public.zad_obligations (user_id, amount) select pg_temp.u(x), 10 from unnest(array['a', 'b', 'k', 'o']) x;
insert into public.zad_pharmacy_items (user_id, name, is_private) select pg_temp.u(x), 'دوا ' || x, false from unnest(array['a', 'b', 'k', 'o']) x;
insert into public.zad_pharmacy_items (user_id, name, is_private) values (pg_temp.u('b'), 'خاص', true);
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at)
  values (pg_temp.u('fam'), pg_temp.u('k'), pg_temp.u('a'), 'location', 'granted', now());
insert into public.zad_family_zones (family_id, member_id, created_by, label, lat, lng)
  values (pg_temp.u('fam'), pg_temp.u('k'), pg_temp.u('a'), 'المدرسة', 30, 31);
insert into public.zad_family_zone_events (zone_id, member_id, family_id, transition, happened_at)
  select id, member_id, family_id, 'enter', now() from public.zad_family_zones;
insert into public.zad_support_tickets (user_id, subject, message) select pg_temp.u(x), 's', 'm' from unnest(array['a', 'b', 'k']) x;
insert into public.zad_voice_provider_state (provider) values ('p1');
insert into public.zad_usage_ledger (user_id, source, kind) select pg_temp.u(x), 'test', 'tts' from unnest(array['a', 'b', 'k']) x;
insert into public.chat_messages (family_id, sender_id, message) values (pg_temp.u('fam'), 'x', 'hi'), (pg_temp.u('fam2'), 'x', 'other');
insert into public.family_messages (family_id, sender_id, message) values (pg_temp.u('fam'), pg_temp.u('a'), 'hi'), (pg_temp.u('fam2'), pg_temp.u('o'), 'other');
\set QUIET 0

-- ── MONEY: zad_transactions, zad_debts, zad_subscriptions, zad_obligations ──
do $$ declare t text; begin
  foreach t in array array['zad_transactions', 'zad_debts', 'zad_subscriptions', 'zad_obligations'] loop
    perform pg_temp.who('a');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'a') = 1, t || ': admin reads own');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'b') = 0, t || ': admin cannot read another adult');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'o') = 0, t || ': admin cannot read another family');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'k') = case when t = 'zad_transactions' then 1 else 0 end,
      t || ': admin reads the child only where a family_admin_read_child policy exists (transactions)');
    perform pg_temp.check(pg_temp.w(format('update public.%I set user_id = user_id where user_id = {a}', t)), t || ': admin writes own');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set user_id = user_id where user_id = {k}', t)), t || ': admin cannot write the child''s rows');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set user_id = user_id where user_id = {b}', t)), t || ': admin cannot write another adult''s rows');
    perform pg_temp.who('b');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'b') = 1, t || ': adult reads own');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'a') = 0, t || ': adult cannot read the admin''s');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'k') = 0, t || ': adult cannot read the child''s');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set user_id = user_id where user_id = {a}', t)), t || ': adult cannot write the admin''s');
    perform pg_temp.who('k');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'k') = 0, t || ': child is blind to own budget rows');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'a') = 0, t || ': child cannot read the admin''s');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set user_id = user_id where user_id = {k}', t)), t || ': child cannot update own budget rows');
    perform pg_temp.check(not pg_temp.w(format('delete from public.%I where user_id = {k}', t)), t || ': child cannot delete own budget rows');
    perform pg_temp.who('o');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'a') = 0 and pg_temp.seen(t, 'user_id', 'k') = 0, t || ': outsider reads nothing of the family');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'o') = 1, t || ': outsider reads own');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set user_id = user_id where user_id = {a}', t)), t || ': outsider cannot write the family''s');
    perform pg_temp.who('anon');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'a') <= 0, t || ': anon reads nothing');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set user_id = user_id where user_id = {a}', t)), t || ': anon writes nothing');
    perform pg_temp.who('svc');
    perform pg_temp.check(pg_temp.seen(t, 'user_id', 'a') = 1 and pg_temp.seen(t, 'user_id', 'k') = 1, t || ': service reads all');
    perform pg_temp.check(pg_temp.w(format('update public.%I set user_id = user_id where user_id = {k}', t)), t || ': service writes all');
  end loop;
  reset role;
end $$;
-- inserts: a child cannot start a budget row either; an adult cannot insert for someone else.
select pg_temp.who('k');
select pg_temp.check(not pg_temp.w('insert into public.zad_transactions (user_id, amount) values ({k}, 1)'), 'zad_transactions: child cannot insert');
select pg_temp.check(not pg_temp.w('insert into public.zad_debts (user_id, remaining_balance) values ({k}, 1)'), 'zad_debts: child cannot insert');
select pg_temp.check(not pg_temp.w('insert into public.zad_subscriptions (user_id, amount) values ({k}, 1)'), 'zad_subscriptions: child cannot insert');
select pg_temp.check(not pg_temp.w('insert into public.zad_obligations (user_id, amount) values ({k}, 1)'), 'zad_obligations: child cannot insert');
select pg_temp.who('b');
select pg_temp.check(pg_temp.w('insert into public.zad_transactions (user_id, amount) values ({b}, 1)'), 'zad_transactions: adult inserts own');
select pg_temp.check(not pg_temp.w('insert into public.zad_transactions (user_id, amount) values ({a}, 1)'), 'zad_transactions: adult cannot insert for the admin');
select pg_temp.who('anon');
select pg_temp.check(not pg_temp.w('insert into public.zad_transactions (user_id, amount) values ({a}, 1)'), 'zad_transactions: anon cannot insert');

-- ── MONEY PROFILE: zad_users (the monthly limit) ──
select pg_temp.who('a');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'a') = 1 and pg_temp.seen('zad_users', 'id', 'k') = 1, 'zad_users: admin reads own and the child''s');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'b') = 0 and pg_temp.seen('zad_users', 'id', 'o') = 0, 'zad_users: admin cannot read another adult or family');
select pg_temp.check(pg_temp.w('update public.zad_users set monthly_limit = 1 where id = {a}'), 'zad_users: admin writes own');
select pg_temp.check(not pg_temp.w('update public.zad_users set monthly_limit = 1 where id = {k}'), 'zad_users: admin cannot write the child''s');
select pg_temp.who('b');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'a') = 0 and pg_temp.seen('zad_users', 'id', 'k') = 0, 'zad_users: adult cannot read others');
select pg_temp.check(not pg_temp.w('update public.zad_users set monthly_limit = 1 where id = {a}'), 'zad_users: adult cannot write the admin''s');
select pg_temp.who('k');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'k') = 1 and pg_temp.seen('zad_users', 'id', 'a') = 0, 'zad_users: child reads own only');
select pg_temp.who('o');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'a') = 0 and pg_temp.seen('zad_users', 'id', 'k') = 0, 'zad_users: outsider reads nothing of the family');
select pg_temp.who('anon');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'a') <= 0 and not pg_temp.w('update public.zad_users set monthly_limit = 1 where id = {a}'), 'zad_users: anon none');
select pg_temp.who('svc');
select pg_temp.check(pg_temp.seen('zad_users', 'id', 'k') = 1 and pg_temp.w('update public.zad_users set monthly_limit = 1 where id = {k}'), 'zad_users: service reads and writes');

-- ── HEALTH: zad_pharmacy_items ──
select pg_temp.who('a');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'b') = 1, 'pharmacy: adult sees another adult''s open medicine, not the private one');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'k') = 0, 'pharmacy: admin cannot read the child''s without the (auto) consent');
select pg_temp.check(pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {a}'), 'pharmacy: admin writes own');
select pg_temp.check(not pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {b}'), 'pharmacy: admin cannot write another adult''s');
select pg_temp.who('b');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'a') = 1 and pg_temp.seen('zad_pharmacy_items', 'user_id', 'k') = 0, 'pharmacy: adult sees the admin''s open medicine, not the child''s');
select pg_temp.check(not pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {a}'), 'pharmacy: adult cannot write the admin''s');
select pg_temp.who('k');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'k') = 0 and pg_temp.seen('zad_pharmacy_items', 'user_id', 'a') = 0, 'pharmacy: child reads nothing');
select pg_temp.check(not pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {k}') and not pg_temp.w('insert into public.zad_pharmacy_items (user_id, name) values ({k}, ''x'')'), 'pharmacy: child writes nothing');
select pg_temp.who('o');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'a') = 0 and pg_temp.seen('zad_pharmacy_items', 'user_id', 'k') = 0, 'pharmacy: outsider reads nothing of the family');
select pg_temp.check(not pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {a}'), 'pharmacy: outsider cannot write');
select pg_temp.who('anon');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'a') <= 0 and not pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {a}'), 'pharmacy: anon none');
select pg_temp.who('svc');
select pg_temp.check(pg_temp.seen('zad_pharmacy_items', 'user_id', 'k') = 1 and pg_temp.w('update public.zad_pharmacy_items set name = name where user_id = {k}'), 'pharmacy: service reads and writes');

-- ── LOCATION: zad_family_zones and events (child only, by consent) ──
do $$ declare t text; begin
  foreach t in array array['zad_family_zones', 'zad_family_zone_events'] loop
    perform pg_temp.who('k');
    perform pg_temp.check(pg_temp.seen(t, 'member_id', 'k') = 1, t || ': child reads what is about them');
    perform pg_temp.who('a');
    perform pg_temp.check(pg_temp.seen(t, 'member_id', 'k') = 1, t || ': follower with a granted location share reads');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set member_id = member_id', t)), t || ': follower cannot write directly');
    perform pg_temp.who('b');
    perform pg_temp.check(pg_temp.seen(t, 'member_id', 'k') = 0, t || ': adult without a share reads nothing');
    perform pg_temp.who('o');
    perform pg_temp.check(pg_temp.seen(t, 'member_id', 'k') = 0, t || ': outsider reads nothing');
    perform pg_temp.who('anon');
    perform pg_temp.check(pg_temp.seen(t, 'member_id', 'k') <= 0, t || ': anon reads nothing');
    perform pg_temp.who('k');
    perform pg_temp.check(not pg_temp.w(format('update public.%I set member_id = member_id', t)) and not pg_temp.w(format('delete from public.%I', t)), t || ': child cannot write directly');
    perform pg_temp.who('svc');
    perform pg_temp.check(pg_temp.seen(t, 'member_id', 'k') = 1, t || ': service reads');
  end loop;
  reset role;
end $$;
-- a revoked share closes it again, at once.
reset role;
update public.zad_family_shares set status = 'revoked' where scope = 'location';
select pg_temp.who('a');
select pg_temp.check(pg_temp.seen('zad_family_zones', 'member_id', 'k') = 0, 'zad_family_zones: revoked share closes the follower''s read');
select pg_temp.who('k');
select pg_temp.check(pg_temp.seen('zad_family_zones', 'member_id', 'k') = 1, 'zad_family_zones: the child still sees what is about them');

-- ── SUPPORT: zad_support_tickets (own only; no parent or admin read) ──
select pg_temp.who('b');
select pg_temp.check(pg_temp.seen('zad_support_tickets', 'user_id', 'b') = 1 and pg_temp.seen('zad_support_tickets', 'user_id', 'a') = 0, 'support tickets: adult reads own only');
select pg_temp.check(pg_temp.w('insert into public.zad_support_tickets (user_id, subject, message) values ({b}, ''s'', ''m'')'), 'support tickets: adult files own');
select pg_temp.check(not pg_temp.w('insert into public.zad_support_tickets (user_id, subject, message) values ({a}, ''s'', ''m'')'), 'support tickets: cannot file as someone else');
select pg_temp.check(not pg_temp.w('update public.zad_support_tickets set status = ''closed'' where user_id = {b}'), 'support tickets: no client update');
select pg_temp.who('a');
select pg_temp.check(pg_temp.seen('zad_support_tickets', 'user_id', 'k') = 0 and pg_temp.seen('zad_support_tickets', 'user_id', 'b') = 0, 'support tickets: the parent does not read the child''s or an adult''s');
select pg_temp.who('k');
select pg_temp.check(pg_temp.seen('zad_support_tickets', 'user_id', 'k') = 1 and pg_temp.w('insert into public.zad_support_tickets (user_id, subject, message) values ({k}, ''s'', ''m'')'), 'support tickets: child reads and files own');
select pg_temp.who('o');
select pg_temp.check(pg_temp.seen('zad_support_tickets', 'user_id', 'a') = 0, 'support tickets: outsider reads nothing');
select pg_temp.who('anon');
select pg_temp.check(pg_temp.seen('zad_support_tickets', 'user_id', 'a') <= 0 and not pg_temp.w('insert into public.zad_support_tickets (user_id, subject, message) values ({a}, ''s'', ''m'')'), 'support tickets: anon none');
select pg_temp.who('svc');
select pg_temp.check(pg_temp.seen('zad_support_tickets', 'user_id', 'a') = 1 and pg_temp.seen('zad_support_tickets', 'user_id', 'k') = 1, 'support tickets: service reads all');

-- ── USAGE LEDGER and VOICE PROVIDER STATE: service only ──
do $$ declare p text; begin
  foreach p in array array['a', 'b', 'k', 'o', 'anon'] loop
    perform pg_temp.who(p);
    perform pg_temp.check(pg_temp.seen('zad_usage_ledger', 'user_id', p) <= 0 and pg_temp.seen('zad_usage_ledger', 'user_id', 'a') <= 0, 'usage ledger: ' || p || ' reads nothing, not even own');
    perform pg_temp.check(not pg_temp.w('update public.zad_usage_ledger set kind = kind') and not pg_temp.w('insert into public.zad_usage_ledger (source, kind) values (''x'', ''y'')'), 'usage ledger: ' || p || ' writes nothing');
    perform pg_temp.check(pg_temp.seen('zad_voice_provider_state', 'provider', 'x') <= 0 and not pg_temp.w('update public.zad_voice_provider_state set ok_count = 1'), 'voice provider state: ' || p || ' none');
  end loop;
  perform pg_temp.who('svc');
  perform pg_temp.check(pg_temp.seen('zad_usage_ledger', 'user_id', 'k') = 1 and pg_temp.w('update public.zad_usage_ledger set kind = kind'), 'usage ledger: service reads and writes');
  perform pg_temp.check(pg_temp.w('update public.zad_voice_provider_state set ok_count = 1'), 'voice provider state: service writes');
  reset role;
end $$;

-- ── FAMILY CHAT: chat_messages and family_messages (members of the family, including the child; nobody else) ──
do $$ declare t text; begin
  foreach t in array array['chat_messages', 'family_messages'] loop
    perform pg_temp.who('a');
    perform pg_temp.check(pg_temp.seen(t, 'family_id', 'fam') = 1 and pg_temp.seen(t, 'family_id', 'fam2') = 0, t || ': admin reads the own family only');
    perform pg_temp.who('b');
    perform pg_temp.check(pg_temp.seen(t, 'family_id', 'fam') = 1 and pg_temp.seen(t, 'family_id', 'fam2') = 0, t || ': adult reads the own family only');
    perform pg_temp.who('k');
    perform pg_temp.check(pg_temp.seen(t, 'family_id', 'fam') = 1 and pg_temp.seen(t, 'family_id', 'fam2') = 0, t || ': child reads the own family only');
    perform pg_temp.who('o');
    perform pg_temp.check(pg_temp.seen(t, 'family_id', 'fam') = 0 and pg_temp.seen(t, 'family_id', 'fam2') = 1, t || ': outsider reads only their own family');
    perform pg_temp.check(not pg_temp.w(format('insert into public.%I (family_id, message) values ({fam}, ''x'')', t)), t || ': outsider cannot post in another family');
    perform pg_temp.who('b');
    perform pg_temp.check(pg_temp.w(format('insert into public.%I (family_id, message) values ({fam}, ''x'')', t)), t || ': a member posts');
    perform pg_temp.check(not pg_temp.w(format('insert into public.%I (family_id, message) values ({fam2}, ''x'')', t)), t || ': a member cannot post in another family');
    perform pg_temp.who('anon');
    perform pg_temp.check(pg_temp.seen(t, 'family_id', 'fam') <= 0 and not pg_temp.w(format('insert into public.%I (family_id, message) values ({fam}, ''x'')', t)), t || ': anon none');
    perform pg_temp.who('svc');
    perform pg_temp.check(pg_temp.seen(t, 'family_id', 'fam') = 1 and pg_temp.seen(t, 'family_id', 'fam2') = 1, t || ': service reads all');
  end loop;
  reset role;
end $$;

reset role;
\echo rls_matrix: all checks passed
