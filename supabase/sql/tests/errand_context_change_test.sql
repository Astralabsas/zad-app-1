-- Slice 1, owner's test 21/12: family life changes while the milk errand is in flight.
-- Every money step re-reads the current state; nothing decided earlier is trusted.
-- Home 1: Mom (1), Dad (2, house money), adult son (3), child (4), Gran (5). Home 2: stranger (6).
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(n int) returns void language sql as $$ select set_config('request.jwt.claim.sub', pg_temp.u(n)::text, false) $$;
create function pg_temp.status(h uuid) returns text language sql as $$ select status from public.zad_agent_handoffs where id = h $$;
-- اللي بيرجع بيبقى jsonb؛ بنقرا ok/status/reason.
create function pg_temp.r(j jsonb, k text) returns text language sql as $$ select j ->> k $$;

-- طلب جديد من p_from لـp_to (زي ما العقل بيكتبه بالـservice role).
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

-- 1. Son accepts in the app; a late «أيوه» (or «لأ») from Telegram changes nothing.
insert into t_h values ('late', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'late'), true), 'status') = 'accepted', 'son accepts in the app');
select set_config('t.role', 'service_role', false);
select pg_temp.check(pg_temp.r(public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'late'), false), 'already') = 'true',
  'a late «لأ» from Telegram does not undo the accept');
select set_config('t.role', '', false);
select pg_temp.check(pg_temp.status((select id from t_h where name = 'late')) = 'accepted', 'still accepted');

-- 2. «جبته» from two channels records one purchase.
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'late'), 'own', 25, 'لبن'), 'status') = 'done', 'done once');
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'late'), 'own', 25, 'لبن'), 'already') = 'true', 'second channel is a no-op');
select pg_temp.check((select count(*) from public.t_purchases) = 1, 'exactly one purchase in the ledger');

-- 3. The house-money limit drops below the amount after the son asked for house money.
insert into t_h values ('limit', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'limit'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'limit'), 'house', 40, 'لبن'), 'status') = 'awaiting_approval', 'waits for Dad');
update public.zad_family_responsibilities set max_amount = 30
 where family_id = pg_temp.f(1) and user_id = pg_temp.u(2) and domain = 'house_money' and revoked_at is null;
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'limit'), true), 'reason') = 'not_found',
  'Dad''s new limit (30) no longer covers 40: the approval is refused at approval time');
select pg_temp.check((select count(*) from public.t_purchases) = 1, 'nothing new recorded');

-- 4. The house-money holder steps down while a request waits: the old holder cannot approve it.
update public.zad_family_responsibilities set max_amount = null
 where family_id = pg_temp.f(1) and user_id = pg_temp.u(2) and domain = 'house_money' and revoked_at is null;
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(2), 'house_money', false), 'on') = 'false', 'Dad steps down');
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'limit'), true), 'reason') = 'not_found',
  'Dad can no longer approve after stepping down');
select pg_temp.check(pg_temp.status((select id from t_h where name = 'limit')) = 'awaiting_approval', 'the request still waits, nothing half-written');
select pg_temp.check((select count(*) from public.t_purchases) = 1, 'still one purchase');

-- 5. The runner can no longer do it: «مش لاقيه» hands the choice back to the sender, no money moves.
insert into t_h values ('gone', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'gone'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable((select id from t_h where name = 'gone')), 'ok') = 'true', 'son says not available');
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'gone'), 'own', 25, 'لبن'), 'ok') = 'false',
  'a stale «جبته» after «مش لاقيه» records nothing');
select pg_temp.check((select count(*) from public.t_purchases) = 1, 'still one purchase');
\echo 'errand_context_change_test: all checks passed'
