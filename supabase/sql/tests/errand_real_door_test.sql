-- م١ الشريحة ١: «جبته» بيعدّي على باب الشرا الحقيقي (فلوس + مخزن)، مش البديل.
-- أم (١، ماسكة فلوس البيت)، ابن بالغ (٣). الشرا الواحد = حركة فلوس واحدة + صنف في المخزن، والفشل في النص
-- مابيسيبش فلوس من غير مخزن ولا طلب مقفول من غير شرا.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.as_user(n int) returns void language sql as $$ select set_config('request.jwt.claim.sub', pg_temp.u(n)::text, false) $$;
create function pg_temp.r(j jsonb, k text) returns text language sql as $$ select j ->> k $$;
insert into auth.users select pg_temp.u(i) from generate_series(1, 3) i on conflict do nothing;
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-000000000001');
insert into public.family_members (family_id, user_id, role, alias) values
  ('f0000000-0000-0000-0000-000000000001', pg_temp.u(1), 'admin', 'Mom'),
  ('f0000000-0000-0000-0000-000000000001', pg_temp.u(3), 'member', 'Son');
create function pg_temp.send() returns uuid language plpgsql as $$
declare v uuid;
begin
  perform set_config('request.jwt.claim.sub', '', false);
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, handoff_kind, payload)
  values ('f0000000-0000-0000-0000-000000000001', pg_temp.u(1), pg_temp.u(3), 'errand',
          jsonb_build_object('domain', 'reminder', 'message', 'هات لبن')) returning id into v;
  return v;
end $$;
create temp table t_h (name text primary key, id uuid);
create function pg_temp.h(n text) returns uuid language sql as $$ select id from t_h where name = n $$;
create function pg_temp.txns(n int) returns bigint language sql as $$ select count(*) from public.zad_transactions where user_id = pg_temp.u(n) $$;
-- المخزن بتاع البيت كله (family_id)، مش بتاع اللي اشترى.
create function pg_temp.milk() returns numeric language sql as $$
  select coalesce(sum(quantity), 0) from public.zad_inventory
   where family_id = 'f0000000-0000-0000-0000-000000000001' and item_name = 'لبن' $$;

select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_responsibility_set(pg_temp.u(1), 'house_money', true), 'on') = 'true', 'Mom takes house money');

-- ── من الجيب: حركة فلوس واحدة على الابن + المخزن ─────────────────────────
insert into t_h values ('own', pg_temp.send());
select pg_temp.as_user(3);
select public.zad_errand_answer(pg_temp.h('own'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('own'), 'own', 30, 'لبن', 2), 'status') = 'done', 'son buys from his pocket');
select pg_temp.check(pg_temp.txns(3) = 1 and pg_temp.txns(1) = 0, 'one money row, on the son''s ledger only');
select pg_temp.check((select amount from public.zad_transactions where user_id = pg_temp.u(3)) = 30, 'amount 30');
select pg_temp.check(exists (select 1 from public.zad_purchases where id = pg_temp.h('own') and user_id = pg_temp.u(3)),
  'the purchase id is the errand id');
select pg_temp.check(pg_temp.milk() = 2, 'the household pantry got 2 milk');
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('own'), 'own', 30, 'لبن', 2), 'already') = 'true', 'a retry is a no-op');
select pg_temp.check(pg_temp.txns(3) = 1 and pg_temp.milk() = 2, 'no second money row, no double milk');

-- ── فلوس البيت: الأم توافق، والشرا على دفترها ────────────────────────────
insert into t_h values ('house', pg_temp.send());
select pg_temp.as_user(3);
select public.zad_errand_answer(pg_temp.h('house'), true);
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('house'), 'house', 45, 'لبن', 1), 'status') = 'awaiting_approval', 'waits for Mom');
select pg_temp.check(pg_temp.txns(1) = 0, 'no money moves before approval');
select pg_temp.as_user(1);
select pg_temp.check(pg_temp.r(public.zad_errand_approve(pg_temp.h('house'), true), 'status') = 'done', 'Mom approves');
select pg_temp.check(pg_temp.txns(1) = 1 and (select amount from public.zad_transactions where user_id = pg_temp.u(1)) = 45,
  'the house money row is on Mom''s ledger');
select pg_temp.check(pg_temp.txns(3) = 1, 'the son''s ledger is untouched');
select pg_temp.check(pg_temp.milk() = 3, 'the same household pantry row went up by 1');

-- ── فشل في النص: المخزن يقع بعد الفلوس، فكله يرجع ─────────────────────────
create function pg_temp.boom() returns trigger language plpgsql as $$ begin raise exception 'pantry_down'; end $$;
create trigger t_boom before insert or update on public.zad_inventory for each row execute function pg_temp.boom();
insert into t_h values ('partial', pg_temp.send());
select pg_temp.as_user(3);
select public.zad_errand_answer(pg_temp.h('partial'), true);
do $$ begin
  perform public.zad_errand_done((select id from t_h where name = 'partial'), 'own', 20, 'لبن', 1);
  raise exception 'FAILED: the pantry failure was swallowed';
exception when others then
  if sqlerrm like 'FAILED:%' then raise; end if;
end $$;
select pg_temp.check((select status from public.zad_agent_handoffs where id = pg_temp.h('partial')) = 'accepted',
  'the errand stays open after the failure');
select pg_temp.check(pg_temp.txns(3) = 1 and not exists (select 1 from public.zad_purchases where id = pg_temp.h('partial')),
  'no money row and no purchase were left behind');
drop trigger t_boom on public.zad_inventory;
select pg_temp.check(pg_temp.r(public.zad_errand_done(pg_temp.h('partial'), 'own', 20, 'لبن', 1), 'status') = 'done', 'the retry works');
select pg_temp.check(pg_temp.txns(3) = 2 and pg_temp.milk() = 4, 'exactly one more money row and one more milk');

\echo 'errand_real_door_test: all checks passed'
