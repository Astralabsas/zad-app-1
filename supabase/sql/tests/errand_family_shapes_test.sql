-- م١ الشريحة ١: العيلة بتختار هيكلها. المسؤولية مش صلة قرابة ولا دور، والبالغ مستقل.
-- نفس عيلة errand_lifecycle_scaffold: أم (١)، أب (٢)، ابن بالغ (٣)، طفل (٤، Child)، جدة (٥)، وغريب (٦) في بيت تاني.
-- الشكل هنا: الأم ماسكة الفلوس، والأب ماسك مشتريات البيت، والابن ماسك رعاية أبوه وأمه بموافقتهم،
-- والجدة مستقلة بقراراتها وفلوسها، والابن مفوّض الجدة في مواعيده بس.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(n int) returns void language sql as $$ select set_config('request.jwt.claim.sub', pg_temp.u(n)::text, false) $$;
create function pg_temp.r(j jsonb, k text) returns text language sql as $$ select j ->> k $$;
create function pg_temp.holds(n int, d text, amt numeric default null, subj int default null) returns boolean language sql as $$
  select public.zad_holds_responsibility_for(pg_temp.f(1), pg_temp.u(n), d, amt, case when subj is null then null else pg_temp.u(subj) end) $$;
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
create function pg_temp.h(n text) returns uuid language sql as $$ select id from t_h where name = n $$;
create function pg_temp.row(n text) returns public.zad_agent_handoffs language sql as $$
  select * from public.zad_agent_handoffs where id = pg_temp.h(n) $$;

-- ── أكتر من مسؤول في نفس المجال، وبعدين الأم بس ماسكة الفلوس ────────────────
select pg_temp.check(pg_temp.holds(1, 'house_money') and pg_temp.holds(2, 'house_money'),
  'two holders of house money in one home: no single "head" is forced');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(1), 'house_money', true, 500), 'on') = 'true',
  'Mom sets her own house-money limit');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(2), 'house_money', false), 'on') = 'false',
  'Dad steps down from money');
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(2), 'groceries', true), 'on') = 'true',
  'Dad takes groceries (nobody held it)');
select pg_temp.check(pg_temp.holds(1, 'house_money', 400) and not pg_temp.holds(1, 'house_money', 600),
  'Mom runs the money, within her limit');
select pg_temp.check(pg_temp.holds(2, 'groceries') and not pg_temp.holds(2, 'house_money'),
  'Dad runs another domain; the admin role gives him no money power');

-- ── الابن مسؤول عن رعاية أهله: بموافقتهم ────────────────────────────────────
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(3), 'care', true, null, null, pg_temp.u(1)), 'needs_consent') = 'true',
  'the son offers to care for Mom: it waits for her consent');
select pg_temp.check(not pg_temp.holds(3, 'care', null, 1), 'no care power before Mom says yes');
select pg_temp.as_user(5);
select pg_temp.check(pg_temp.r(public.zad_responsibility_consent(
  (select id from public.zad_family_responsibilities where subject_user = pg_temp.u(1) and revoked_at is null), true), 'reason') = 'not_found',
  'only Mom herself can consent, not Gran');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_responsibility_consent(
  (select id from public.zad_family_responsibilities where subject_user = pg_temp.u(1) and revoked_at is null), true), 'on') = 'true',
  'Mom consents');
select pg_temp.check(pg_temp.holds(3, 'care', null, 1), 'the son now cares for Mom');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(3), 'care', true, null, null, pg_temp.u(2)), 'needs_consent') = 'false',
  'Dad gives his own care to the son: active at once');
select pg_temp.check(pg_temp.holds(3, 'care', null, 2) and pg_temp.holds(3, 'care', null, 1),
  'one adult, responsible for both parents, with two separate rows');
select pg_temp.check(not pg_temp.holds(3, 'house_money') and not pg_temp.holds(3, 'care', null, 5),
  'caring for the parents gives no money power and nothing over Gran');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(3), 'care', false, null, null, pg_temp.u(1)), 'on') = 'false',
  'Mom can withdraw her consent any time');
select pg_temp.check(not pg_temp.holds(3, 'care', null, 1) and pg_temp.holds(3, 'care', null, 2),
  'withdrawing for Mom leaves Dad''s care untouched');

-- ── بالغ يفوّض في مواعيده بس، من غير ما فلوسه تبان ─────────────────────────
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(5), 'appointments', true, null, now() + interval '30 days', pg_temp.u(3)), 'needs_consent') = 'false',
  'the son delegates his appointments to Gran for 30 days');
select pg_temp.check(pg_temp.holds(5, 'appointments', null, 3)
  and not pg_temp.holds(5, 'house_money') and not pg_temp.holds(5, 'care', null, 3),
  'Gran gets appointments only: no money, no care');
grant select on public.zad_family_responsibilities, public.family_members to authenticated;
set role authenticated;
select pg_temp.as_user(1);
select pg_temp.check((select count(*) from public.zad_family_responsibilities where subject_user = pg_temp.u(3)) = 0,
  'Mom does not even see that the son delegated his appointments (RLS)');
select pg_temp.check((select count(*) from public.zad_family_responsibilities where subject_user is null and revoked_at is null) >= 2,
  'house-wide rules stay visible to the family');
select pg_temp.as_user(5);
select pg_temp.check((select count(*) from public.zad_family_responsibilities where subject_user = pg_temp.u(3)) = 1,
  'Gran sees the delegation she holds');
select pg_temp.as_user(6);
select pg_temp.check((select count(*) from public.zad_family_responsibilities) = 1,
  'the stranger sees only their own home''s rule');
reset role;

-- ── الطفل: نموذج حماية منفصل ──────────────────────────────────────────────
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(4), 'groceries', true), 'reason') in ('minor', 'not_allowed'),
  'the child holds no responsibility');
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(3), 'care', true, null, null, pg_temp.u(4)), 'reason') = 'minor_subject',
  'child protection is not the adult care-by-consent model');

-- ── أدوار منفصلة: المنفّذ، وصاحب القرار، وصاحب الفلوس، والمستفيد ──────────
insert into t_h values ('roles', pg_temp.send(5, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer(pg_temp.h('roles'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('roles'), 'house', 40, 'لبن', 2), 'status') = 'awaiting_approval',
  'the son asks the house to pay');
select pg_temp.as_user(2);
select pg_temp.check(pg_temp.r(public.zad_errand_approve(pg_temp.h('roles'), true), 'reason') = 'not_found',
  'Dad (admin, groceries) cannot approve money he does not hold');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_errand_approve(pg_temp.h('roles'), true), 'status') = 'done', 'Mom approves');
select pg_temp.check((pg_temp.row('roles')).to_user_id = pg_temp.u(3)
  and (pg_temp.row('roles')).approved_by = pg_temp.u(1)
  and (pg_temp.row('roles')).paid_by = pg_temp.u(1)
  and (pg_temp.row('roles')).for_user = pg_temp.u(5),
  'buyer = son, decider = Mom, money = Mom''s ledger, beneficiary = Gran: four separate columns');

-- ── الجدة مستقلة: فلوسها بقرارها ───────────────────────────────────────────
insert into t_h values ('gran_own', pg_temp.send(3, 5));
select pg_temp.as_user(5);
select public.zad_errand_answer(pg_temp.h('gran_own'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('gran_own'), 'own', 25, 'عيش'), 'status') = 'done',
  'Gran pays from her pocket: no family approval');
select pg_temp.check((pg_temp.row('gran_own')).approved_by is null and (pg_temp.row('gran_own')).paid_by = pg_temp.u(5)
  and (pg_temp.row('gran_own')).house_amount is null,
  'nobody approved, her ledger paid, and the amount is not on the shared row');

-- ── المنتج مش موجود: بديل بموافقة اللي طلب ─────────────────────────────────
insert into t_h values ('alt', pg_temp.send(5, 3));
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable(pg_temp.h('alt'), 'لبن'), 'reason') = 'not_accepted',
  'no alternative before accepting');
select public.zad_errand_answer(pg_temp.h('alt'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable(pg_temp.h('alt'), 'لبن خالي الدسم'), 'status') = 'alt_proposed',
  'the runner proposes an alternative');
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer(pg_temp.h('alt'), true), 'reason') = 'not_found',
  'the runner cannot approve his own alternative');
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('alt'), 'own', 30, 'لبن خالي الدسم'), 'reason') = 'not_accepted',
  'no buying before the requester agrees');
select pg_temp.as_user(5);
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer(pg_temp.h('alt'), true), 'status') = 'alt_accepted', 'Gran accepts it');
select pg_temp.check((pg_temp.row('alt')).item_name = 'لبن خالي الدسم', 'the item is now the alternative');
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer(pg_temp.h('alt'), false), 'already') = 'true', 'a second answer changes nothing');
select pg_temp.as_user(3);
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('alt'), 'own', 30, 'لبن خالي الدسم'), 'status') = 'done',
  'the runner buys the agreed alternative');
insert into t_h values ('alt_no', pg_temp.send(5, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer(pg_temp.h('alt_no'), true);
select public.zad_errand_unavailable(pg_temp.h('alt_no'), 'جبنة');
select pg_temp.as_user(5);
select pg_temp.check(pg_temp.r(public.zad_errand_alt_answer(pg_temp.h('alt_no'), false), 'status') = 'unavailable', 'Gran refuses the alternative');
insert into t_h values ('none', pg_temp.send(5, 3));
select pg_temp.as_user(3);
select public.zad_errand_answer(pg_temp.h('none'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_unavailable(pg_temp.h('none')), 'status') = 'unavailable', 'not found and no alternative closes it');
select pg_temp.check(not exists (select 1 from public.t_purchases where id in (pg_temp.h('alt_no'), pg_temp.h('none'))),
  'nothing was bought for the closed ones');

-- ── محدش رد: ينتهي ويتحوّل ─────────────────────────────────────────────────
insert into t_h values ('quiet', pg_temp.send(5, 3));
select pg_temp.as_user(3);
do $$ begin perform public.zad_errand_expire_service(pg_temp.h('quiet')); raise exception 'FAILED: app expired an errand'; exception when insufficient_privilege then null; end $$;
select set_config('t.role', 'service_role', false);
select pg_temp.check(pg_temp.r(public.zad_errand_expire_service(pg_temp.h('quiet')), 'status') = 'expired', 'the cron expires it');
select pg_temp.check(pg_temp.r(public.zad_errand_expire_service(pg_temp.h('quiet')), 'already') = 'true', 'twice is a no-op');
select set_config('t.role', '', false);
select pg_temp.check((select to_user_id from public.zad_agent_handoffs where payload ->> 'rerouted_from' = pg_temp.h('quiet')::text)
  not in (pg_temp.u(3), pg_temp.u(4), pg_temp.u(5)),
  'it moves to another adult: not the silent son, not the child, not the sender');

\echo 'errand_family_shapes_test: all checks passed'
