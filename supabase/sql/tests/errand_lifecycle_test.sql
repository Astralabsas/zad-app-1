-- م١ الشريحة ١: رحلة «محتاجين لبن» على العيلة المرجعية.
-- بيت ١: أم (١، أدمن)، أب (٢، أدمن ومسؤول فلوس البيت)، ابن بالغ (٣، عضو عادي)، طفل (٤، Child)، جدة (٥، عضو).
-- بيت ٢: غريب (٦). المسؤولية بتتشال من الأم في الأول عشان نثبت إنها مش من الدور.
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

-- ── المسؤولية: من الأدمن كبداية، بتتشال من صاحبها، والقاصر مايمسكهاش ─────────
select pg_temp.check((select count(*) from public.zad_family_responsibilities where revoked_at is null) = 3,
  'seed: the three adult admins (Mom, Dad, Stranger) hold house money');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(1), 'house_money', false), 'on') = 'false',
  'Mom steps down from house money herself');
select pg_temp.check(not public.zad_holds_responsibility(pg_temp.f(1), pg_temp.u(1), 'house_money', null),
  'Mom is still admin but no longer holds house money: authority is not the role');
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(2), 'house_money', false), 'reason') = 'not_allowed',
  'adult son cannot strip Dad of a responsibility he did not grant');
select pg_temp.as_user(5);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(5), 'house_money', true), 'reason') = 'not_allowed',
  'Gran cannot self-grant while someone holds it');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(4), 'house_money', true), 'reason') = 'minor',
  'a Child Mode member never holds house money');
insert into public.zad_family_responsibilities (family_id, user_id, domain) values (pg_temp.f(1), pg_temp.u(4), 'house_money');
select pg_temp.check(not public.zad_holds_responsibility(pg_temp.f(1), pg_temp.u(4), 'house_money', 1),
  'even a stray row never lets a Child Mode member hold house money');
delete from public.zad_family_responsibilities where user_id = pg_temp.u(4);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(6), 'house_money', true), 'reason') = 'not_found',
  'no responsibility across homes');

-- ── ١، ٣، ٤: الطلب، الرفض، والتحويل (بيعدّي الطفل) ──────────────────────────
insert into t_h values ('milk', pg_temp.send(1, 3));
select pg_temp.as_user(6);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'milk'), true), 'reason') = 'not_found',
  'a stranger cannot answer');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'milk'), true), 'reason') = 'not_found',
  'the sender cannot answer for the son');
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'milk'), false), 'rerouted_to') = 'Dad',
  'son declines, the errand goes to Dad (not Mom the sender)');
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'milk'), true), 'already') = 'true',
  'a second answer (double tap, retry) changes nothing');
insert into t_h select 'milk2', id from public.zad_agent_handoffs where payload ->> 'rerouted_from' = (select id::text from t_h where name = 'milk');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'milk2'), false), 'rerouted_to') = 'Gran',
  'Dad declines, it skips the child and goes to Gran');
insert into t_h select 'milk3', id from public.zad_agent_handoffs where payload ->> 'rerouted_from' = (select id::text from t_h where name = 'milk2');
select pg_temp.as_user(5);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'milk3'), false), 'rerouted_to') is null,
  'after two reroutes it stops');
select pg_temp.check((select count(*) from public.zad_agent_handoffs where to_user_id = pg_temp.u(4)) = 0,
  'nothing was ever routed to the child');
insert into t_h values ('money', pg_temp.send(1, 3, 'financial'));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_answer((select id from t_h where name = 'money'), false), 'rerouted_to') is null,
  'a money errand is never rerouted');

-- ── ٥، ٦، ٧: فلوس البيت بموافقة، وفلوس الجيب من غير موافقة ولا كشف ──────────
insert into t_h values ('house', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'house'), 'house', 30, 'لبن'), 'reason') = 'not_accepted',
  'cannot finish before accepting');
select public.zad_errand_answer((select id from t_h where name = 'house'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'house'), 'house', 30, 'لبن', 2), 'status') = 'awaiting_approval',
  'adult son paying from the house waits for the house-money holder');
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'house'), 'house', 30, 'لبن', 2), 'already') = 'true',
  'tapping «جبته» twice does nothing more');
select pg_temp.check((select count(*) from public.t_purchases) = 0, 'nothing recorded before approval');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'house'), true), 'reason') = 'not_found',
  'Mom (admin, but stepped down) cannot approve house money');
select pg_temp.check(jsonb_array_length(public.zad_errand_inbox()) >= 1
  and (public.zad_errand_inbox() -> 0 ->> 'role') = 'sent', 'Mom sees her request');
select pg_temp.as_user(2);
select pg_temp.check(exists (select 1 from jsonb_array_elements(public.zad_errand_inbox()) e
  where e ->> 'role' = 'approve' and (e ->> 'house_amount')::numeric = 30), 'Dad sees it waiting for his approval');
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'house'), true), 'status') = 'done',
  'Dad approves, the errand is done');
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'house'), true), 'already') = 'true',
  'a second approval does nothing');
select pg_temp.check((select count(*) from public.t_purchases where id = (select id from t_h where name = 'house')
  and user_id = pg_temp.u(2) and amount = 30) = 1, 'one purchase, on the house budget holder, id = the errand');
select pg_temp.check((select to_user_id = pg_temp.u(3) and approved_by = pg_temp.u(2) and paid_from = 'house'
  from public.zad_agent_handoffs where id = (select id from t_h where name = 'house')),
  'buyer (son), payer of record (Dad), beneficiary (Mom''s request) and source (house) are kept apart');
select pg_temp.check((select string_agg(coalesce(from_status, '-') || '>' || to_status, ',' order by id) from public.zad_errand_log
  where handoff_id = (select id from t_h where name = 'house')) = '->pending,pending>accepted,accepted>awaiting_approval,awaiting_approval>done',
  'every transition is in the log');

insert into t_h values ('own', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'own'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'own'), 'own', 25, 'لبن'), 'status') = 'done',
  'an adult paying from his own pocket needs nobody''s approval');
select pg_temp.check((select user_id = pg_temp.u(3) from public.t_purchases where id = (select id from t_h where name = 'own')),
  'own money goes on his own ledger');
select pg_temp.as_user(1);
select pg_temp.check((select e ->> 'house_amount' is null and e ->> 'paid_from' = 'own' and e ->> 'status' = 'done'
  from jsonb_array_elements(public.zad_errand_inbox()) e where e ->> 'id' = (select id::text from t_h where name = 'own')),
  'Mom sees «done, from his pocket» but not the amount');
select pg_temp.check((select house_amount is null from public.zad_agent_handoffs where id = (select id from t_h where name = 'own')),
  'the own amount is not stored where the sender can read it');

-- رفض فلوس البيت: القرار يرجع للمشتري.
insert into t_h values ('refused', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'refused'), true);
select public.zad_errand_done((select id from t_h where name = 'refused'), 'house', 40, 'لبن');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'refused'), false), 'status') = 'approval_declined',
  'Dad refuses house money');
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'refused'), 'house', 40, 'لبن'), 'reason') = 'not_accepted',
  'cannot ask the house again for the same errand');
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'refused'), 'own', 40, 'لبن'), 'status') = 'done',
  'he can still close it from his own pocket');

-- ── ١٠، ١٢: فشل، إعادة، ومن غير تكرار ───────────────────────────────────────
insert into t_h values ('retry', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'retry'), true);
select set_config('t.fail_purchase', 'on', false);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'retry'), 'own', 20, 'لبن'), 'reason') = 'store_down',
  'a failed write reports the reason');
select pg_temp.check(pg_temp.status((select id from t_h where name = 'retry')) = 'accepted', 'and leaves the errand retryable');
select set_config('t.fail_purchase', 'off', false);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'retry'), 'own', 20, 'لبن'), 'status') = 'done',
  'the retry succeeds');
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'retry'), 'own', 20, 'لبن'), 'already') = 'true',
  'a replay after success writes nothing');
select pg_temp.check((select count(*) from public.t_purchases where id = (select id from t_h where name = 'retry')) = 1, 'exactly one purchase');

-- ── تفويض بحد: Dad يدّي الابن فلوس البيت لحد ٥٠ ─────────────────────────────
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(3), 'house_money', true, 50), 'on') = 'true',
  'Dad delegates house money up to 50 to the adult son');
insert into t_h values ('small', pg_temp.send(1, 3)), ('big', pg_temp.send(1, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer((select id from t_h where name = 'small'), true);
select public.zad_errand_answer((select id from t_h where name = 'big'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'small'), 'house', 30, 'لبن'), 'status') = 'done',
  'within his limit it closes at once');
select pg_temp.check(pg_temp.r(public.zad_errand_done((select id from t_h where name = 'big'), 'house', 80, 'لحمة'), 'status') = 'awaiting_approval',
  'above his limit it waits for approval');
select pg_temp.check(pg_temp.r(public.zad_errand_approve((select id from t_h where name = 'big'), true), 'reason') = 'not_found',
  'he cannot approve above his own limit');
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(3), 'house_money', false), 'on') = 'false',
  'he can hand it back himself');

-- ── ١١: الصلاحيات من قاعدة البيانات نفسها ───────────────────────────────────
select pg_temp.as_user(6);
select pg_temp.check(jsonb_array_length(public.zad_errand_inbox()) = 0, 'a stranger sees no errand');
grant select on public.zad_agent_handoffs to authenticated;
set role authenticated;
select pg_temp.check((select count(*) from public.zad_errand_log) = 0, 'a stranger reads no transition (RLS)');
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-000000000004', false);
select pg_temp.check((select count(*) from public.zad_errand_log) = 0, 'the child reads none either');
reset role;
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_errand_answer_service(uuid, uuid, boolean)', 'execute'),
  'the app cannot call the bot''s answer');
select set_config('t.role', 'service_role', false);
insert into t_h values ('bot', pg_temp.send(1, 3));
select pg_temp.check(pg_temp.r(public.zad_errand_answer_service(pg_temp.u(3), (select id from t_h where name = 'bot'), true), 'status') = 'accepted',
  'the bot answers for the verified user through the same rules');
select set_config('t.role', '', false);
\echo 'errand_lifecycle_test: all checks passed'
