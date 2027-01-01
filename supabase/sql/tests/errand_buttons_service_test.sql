-- Tests for 20261234310000_errand_buttons_service.sql: Telegram's service-role
-- twins run the exact same errand lifecycle logic as the app's authenticated RPCs.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(n int) returns void language sql as $$ select set_config('request.jwt.claim.sub', pg_temp.u(n)::text, false) $$;
create function pg_temp.r(j jsonb, k text) returns text language sql as $$ select j ->> k $$;
create function pg_temp.send(p_from int, p_to int, p_domain text default 'reminder') returns uuid language plpgsql as $$
declare v uuid;
begin
  perform set_config('request.jwt.claim.sub', '', false);
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, payload)
  values (pg_temp.f(1), pg_temp.u(p_from), pg_temp.u(p_to), 'errand',
          jsonb_build_object('domain', p_domain, 'message', 'هات لبن')) returning id into v;
  return v;
end $$;
create temp table t_h (name text primary key, id uuid);

-- ── 1. Privilege lockdown ────────────────────────────────────────────────────
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_unavailable_service(uuid, uuid, text)', 'execute'), 'authenticated cannot call unavailable_service');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_unavailable_service(uuid, uuid, text)', 'execute'), 'anon cannot call unavailable_service');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_unavailable_impl(uuid, uuid, text)', 'execute'), 'authenticated cannot call unavailable_impl');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_unavailable_impl(uuid, uuid, text)', 'execute'), 'anon cannot call unavailable_impl');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_alt_answer_service(uuid, uuid, boolean)', 'execute'), 'authenticated cannot call alt_answer_service');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_alt_answer_service(uuid, uuid, boolean)', 'execute'), 'anon cannot call alt_answer_service');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_alt_answer_impl(uuid, uuid, boolean)', 'execute'), 'authenticated cannot call alt_answer_impl');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_alt_answer_impl(uuid, uuid, boolean)', 'execute'), 'anon cannot call alt_answer_impl');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_done_service(uuid, uuid, text, numeric, text, numeric)', 'execute'), 'authenticated cannot call done_service');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_done_service(uuid, uuid, text, numeric, text, numeric)', 'execute'), 'anon cannot call done_service');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_done_impl(uuid, uuid, text, numeric, text, numeric)', 'execute'), 'authenticated cannot call done_impl');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_done_impl(uuid, uuid, text, numeric, text, numeric)', 'execute'), 'anon cannot call done_impl');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_approve_service(uuid, uuid, boolean)', 'execute'), 'authenticated cannot call approve_service');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_approve_service(uuid, uuid, boolean)', 'execute'), 'anon cannot call approve_service');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_approve_impl(uuid, uuid, boolean)', 'execute'), 'authenticated cannot call approve_impl');
select pg_temp.check(not has_function_privilege('anon', 'public.zad_errand_approve_impl(uuid, uuid, boolean)', 'execute'), 'anon cannot call approve_impl');

-- Non-service role raises 42501 on every _service twin.
insert into t_h values ('guard', pg_temp.send(1, 3));
do $$
begin
  perform public.zad_errand_unavailable_service(pg_temp.u(3), (select id from t_h where name = 'guard'), null);
  raise exception 'FAILED: unavailable_service allowed non-service_role';
exception when sqlstate '42501' then null;
end $$;
do $$
begin
  perform public.zad_errand_alt_answer_service(pg_temp.u(1), (select id from t_h where name = 'guard'), true);
  raise exception 'FAILED: alt_answer_service allowed non-service_role';
exception when sqlstate '42501' then null;
end $$;
do $$
begin
  perform public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'guard'), 'own', 10, 'لبن', 1);
  raise exception 'FAILED: done_service allowed non-service_role';
exception when sqlstate '42501' then null;
end $$;
do $$
begin
  perform public.zad_errand_approve_service(pg_temp.u(2), (select id from t_h where name = 'guard'), true);
  raise exception 'FAILED: approve_service allowed non-service_role';
exception when sqlstate '42501' then null;
end $$;

-- ── 2. Service-role lifecycle flows ──────────────────────────────────────────
select set_config('t.role', 'service_role', false);

-- Runner closes an errand with done (own money) through _service twin.
insert into t_h values ('own', pg_temp.send(1, 3));
select pg_temp.check(pg_temp.r(public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'own'), true), 'status') = 'accepted',
  'runner accepts via service');
select pg_temp.check(pg_temp.r(public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'own'), 'own', 30, 'لبن', 1), 'status') = 'done',
  'runner closes with done (own) via service');
select pg_temp.check(pg_temp.r(public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'own'), 'own', 30, 'لبن', 1), 'already') = 'true',
  'replay returns already');
select pg_temp.check((select paid_from = 'own' and house_amount is null from public.zad_agent_handoffs where id = (select id from t_h where name = 'own')),
  'own money stores no house_amount');
select pg_temp.check((select count(*) from public.t_purchases where id = (select id from t_h where name = 'own') and user_id = pg_temp.u(3) and amount = 30) = 1,
  'one purchase recorded on runner ledger');

-- Runner requests house money -> awaiting_approval -> approver approves / declines via _service twins.
insert into t_h values ('house', pg_temp.send(1, 3));
select public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'house'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'house'), 'house', 45, 'لبن', 2), 'status') = 'awaiting_approval',
  'house money from non-holder waits for approval');
select pg_temp.check((select count(*) from public.t_purchases where id = (select id from t_h where name = 'house')) = 0,
  'no purchase before approval');
select pg_temp.check(pg_temp.r(public.zad_errand_approve_service(pg_temp.u(3), (select id from t_h where name = 'house'), true), 'reason') = 'not_found',
  'runner without house_money cannot approve');
select pg_temp.check(pg_temp.r(public.zad_errand_approve_service(pg_temp.u(2), (select id from t_h where name = 'house'), true), 'status') = 'done',
  'Dad approves house money via service');
select pg_temp.check((select count(*) from public.t_purchases where id = (select id from t_h where name = 'house') and user_id = pg_temp.u(2) and amount = 45) = 1,
  'purchase recorded on approver ledger');

insert into t_h values ('house_no', pg_temp.send(1, 3));
select public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'house_no'), true);
select public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'house_no'), 'house', 40, 'لبن', 1);
select pg_temp.check(pg_temp.r(public.zad_errand_approve_service(pg_temp.u(2), (select id from t_h where name = 'house_no'), false), 'status') = 'approval_declined',
  'Dad declines house money via service');
select pg_temp.check(pg_temp.r(public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'house_no'), 'house', 40, 'لبن', 1), 'reason') = 'not_accepted',
  'runner cannot retry house money after decline');
select pg_temp.check(pg_temp.r(public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'house_no'), 'own', 40, 'لبن', 1), 'status') = 'done',
  'runner can still close from own pocket');

-- Unavailable (no alternative) via _service twin.
insert into t_h values ('gone', pg_temp.send(1, 3));
select public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'gone'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable_service(pg_temp.u(1), (select id from t_h where name = 'gone')), 'reason') = 'not_found',
  'sender cannot mark errand unavailable');
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable_service(pg_temp.u(3), (select id from t_h where name = 'gone')), 'status') = 'unavailable',
  'runner marks unavailable via service');
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable_service(pg_temp.u(3), (select id from t_h where name = 'gone')), 'already') = 'true',
  'unavailable replay returns already');

-- Alternative proposed by runner, accepted by asker, closed by runner via _service twins.
insert into t_h values ('alt_ok', pg_temp.send(1, 3));
select public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'alt_ok'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable_service(pg_temp.u(3), (select id from t_h where name = 'alt_ok'), 'لبن خالي الدسم'), 'status') = 'alt_proposed',
  'runner proposes alternative via service');
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer_service(pg_temp.u(3), (select id from t_h where name = 'alt_ok'), true), 'reason') = 'not_found',
  'runner cannot answer their own alternative');
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer_service(pg_temp.u(1), (select id from t_h where name = 'alt_ok'), true), 'status') = 'alt_accepted',
  'asker accepts alternative via service');
select pg_temp.check((select item_name = 'لبن خالي الدسم' from public.zad_agent_handoffs where id = (select id from t_h where name = 'alt_ok')),
  'item_name updated to accepted alternative');
select pg_temp.check(pg_temp.r(public.zad_errand_done_service(pg_temp.u(3), (select id from t_h where name = 'alt_ok'), 'own', 32, 'لبن خالي الدسم', 1), 'status') = 'done',
  'runner closes errand after alternative accepted');

-- Alternative refused by asker via _service twin.
insert into t_h values ('alt_no', pg_temp.send(1, 3));
select public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'alt_no'), true);
select public.zad_errand_unavailable_service(pg_temp.u(3), (select id from t_h where name = 'alt_no'), 'جبنة');
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer_service(pg_temp.u(1), (select id from t_h where name = 'alt_no'), false), 'status') = 'unavailable',
  'asker refuses alternative via service');

-- ── 3. Authenticated app wrappers still behave the same ──────────────────────
select set_config('t.role', '', false);
insert into t_h values ('app', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'app'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable((select id from t_h where name = 'app'), 'زبادي'), 'status') = 'alt_proposed',
  'app wrapper unavailable works');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer((select id from t_h where name = 'app'), true), 'status') = 'alt_accepted',
  'app wrapper alt_answer works');
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'app'), 'house', 50, 'زبادي', 1), 'status') = 'awaiting_approval',
  'app wrapper done works');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'app'), true), 'status') = 'done',
  'app wrapper approve works');

\echo 'errand_buttons_service_test: all checks passed'
