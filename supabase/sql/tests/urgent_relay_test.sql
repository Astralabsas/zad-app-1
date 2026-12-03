-- E31-د: العاجل بس يروح كمان لصاحي، وبموافقة النايم. بعد: سلسلة sos_unacked_test، urgent_relay_scaffold، 20261203190000.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.msg() returns uuid language sql immutable as $$ select 'c0000000-0000-0000-0000-000000000001'::uuid $$;
-- منطقة زمنية الساعة فيها دلوقتي p_hour (Etc/GMT إشارتها معكوسة).
create function pg_temp.tz(p_hour int) returns text language sql as $$
  select 'Etc/GMT' || case when n >= 0 then '-' else '+' end || abs(n)
    from (select case when d > 14 then d - 24 else d end as n
            from (select mod(p_hour - extract(hour from now() at time zone 'UTC')::int + 24, 24) as d) a) b $$;
create function pg_temp.sleeping(x text) returns void language sql as $$
  update public.zad_users set country = pg_temp.tz(3) where id = pg_temp.u(x) $$;
create function pg_temp.waking(x text) returns void language sql as $$
  update public.zad_users set country = pg_temp.tz(14) where id = pg_temp.u(x) $$;
create function pg_temp.me(x text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', pg_temp.u(x)::text, false) $$;
create function pg_temp.opt(x text, p_on boolean) returns text language plpgsql as $$
declare r jsonb;
begin perform pg_temp.me(x); r := public.zad_urgent_relay_set(p_on); return coalesce(r ->> 'reason', 'ok'); end $$;

-- ماما a1 (admin)، بابا b2 (spouse)، خالو c3، يوسف d4 قاصر، غريب e6 في عيلة تانية.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','b2','c3','d4','e6']) x;
insert into public.family_members (family_id, user_id, alias, role, member_kind, created_at)
select ('f0000000-0000-0000-0000-00000000000' || f)::uuid, pg_temp.u(x), n, r, k, now() - make_interval(days => d)
  from (values (1, 'a1', 'ماما', 'admin', 'parent', 9), (1, 'b2', 'بابا', 'member', 'spouse', 8),
               (1, 'c3', 'خالو', 'member', 'relative', 7), (1, 'd4', 'يوسف', 'child', 'child', 6),
               (2, 'e6', 'غريب', 'admin', 'parent', 9)) v(f, x, n, r, k, d);
insert into public.zad_users (id) select pg_temp.u(x) from unnest(array['a1','b2','c3','d4','e6']) x;
select pg_temp.waking(x) from unnest(array['a1','c3','d4','e6']) x;
select pg_temp.sleeping('b2');

-- ماما بعتت SOS من ١٦ دقيقة ⇒ بابا (النايم) هو البديل.
insert into public.chat_messages (id, family_id, sender_id, message, message_type, created_at)
select pg_temp.msg(), family_id, id::text, 'طوارئ', 'SOS', now() - interval '16 minutes' from public.family_members where user_id = pg_temp.u('a1');
select pg_temp.check(public.zad_enqueue_sos_unacked() = 1, 'escalated');
create temp table m as select id from public.zad_voice_moments where moment = 'urgent_sos_unacked';
create function pg_temp.relay() returns uuid language sql as $$ select public.zad_urgent_relay((select id from m)) $$;
create function pg_temp.copies() returns int language sql as $$
  select count(*)::int from public.zad_voice_moments where facts ? 'relayed_from' $$;

-- مقفول افتراضياً.
select pg_temp.me('b2');
select pg_temp.check(public.zad_urgent_relay_setting() = '{"eligible":true,"on":false}'::jsonb, 'off by default');
select pg_temp.check(pg_temp.relay() is null and pg_temp.copies() = 0, 'no consent, nothing moves');
select pg_temp.check(pg_temp.opt('d4', true) = 'minor_not_allowed', 'a minor cannot opt in');
select pg_temp.me('d4');
select pg_temp.check(not (public.zad_urgent_relay_setting() ->> 'eligible')::boolean, 'a minor is not offered it');

select pg_temp.check(pg_temp.opt('b2', true) = 'ok', 'opt in');
-- صاحي = مفيش نسخة. ونشط دلوقتي = صاحي.
select pg_temp.waking('b2');
select pg_temp.check(pg_temp.relay() is null, 'awake: delivered to him only');
select pg_temp.sleeping('b2');
insert into public.zad_product_events (user_id, name) values (pg_temp.u('b2'), 'app_open');
select pg_temp.check(pg_temp.relay() is null, 'just used the app: awake');
delete from public.zad_product_events;
-- مفيش حد صاحي مسموح له (القاصر والغريب واللي بعت برا) = مفيش نسخة، والأصلي زي ما هو.
select pg_temp.sleeping('c3');
select pg_temp.check(pg_temp.relay() is null, 'nobody awake and allowed');
select pg_temp.check(pg_temp.copies() = 0, 'no copy at all');
select pg_temp.waking('c3');

select pg_temp.check(pg_temp.relay() = pg_temp.u('c3'), 'one awake adult of the same home');
select pg_temp.check(pg_temp.relay() is null and pg_temp.copies() = 1, 'once');
select pg_temp.check((select user_id = pg_temp.u('b2') and status = 'pending' and not facts ? 'relayed_from'
  from public.zad_voice_moments where id = (select id from m)), 'the sleeper keeps the alert untouched');
select pg_temp.check((select facts ->> 'relayed_from' = pg_temp.u('b2')::text and facts ->> 'relayed_from_name' = 'بابا'
  and facts ->> 'message_id' = pg_temp.msg()::text from public.zad_voice_moments where facts ? 'relayed_from'), 'facts');
select pg_temp.check(public.zad_urgent_relay(id) is null, 'a copy is never relayed again') from public.zad_voice_moments where facts ? 'relayed_from';

create function pg_temp.relevant() returns boolean language sql as $$
  select public.zad_urgent_relay_relevant(user_id, moment, facts) from public.zad_voice_moments where facts ? 'relayed_from' $$;
select pg_temp.check(pg_temp.relevant(), 'relevant');
select pg_temp.check(pg_temp.opt('b2', false) = 'ok', 'opt out');
select pg_temp.check(not pg_temp.relevant(), 'consent withdrawn before sending: not sent');
select pg_temp.opt('b2', true);
select pg_temp.check(public.zad_sos_ack_core(pg_temp.u('c3'), pg_temp.msg()) ->> 'ok' = 'true', 'the awake adult can acknowledge');
select pg_temp.check(not pg_temp.relevant(), 'acknowledged: not sent');

-- اللحظة غير العاجلة عمرها ما تتنقل.
insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key) values (pg_temp.u('b2'), 'good_morning', '{}', 'g');
select pg_temp.check(public.zad_urgent_relay(id) is null, 'non-urgent stays') from public.zad_voice_moments where dedupe_key = 'g';

-- الدوا: اللي صاحبه رافض يشاركه أدويته مايستلمش.
insert into public.zad_family_shares values ('f0000000-0000-0000-0000-000000000001', pg_temp.u('a1'), pg_temp.u('c3'), 'medicines', 'declined');
select pg_temp.check(not public.zad_urgent_relay_may(pg_temp.u('c3'), 'urgent_dose_unconfirmed',
  jsonb_build_object('patient_user_id', pg_temp.u('a1'))), 'same permission as the original alert');
select pg_temp.check(not public.zad_urgent_relay_may(pg_temp.u('e6'), 'urgent_dose_unconfirmed',
  jsonb_build_object('patient_user_id', pg_temp.u('a1'))), 'never another family');

-- الخروج من العيلة بيمسح الموافقة.
delete from public.family_members where user_id = pg_temp.u('b2');
select pg_temp.check((select count(*) = 0 from public.zad_urgent_relay_consent where user_id = pg_temp.u('b2')), 'consent gone');
select 'urgent_relay: all checks passed';
