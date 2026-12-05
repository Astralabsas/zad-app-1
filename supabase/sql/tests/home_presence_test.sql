-- ٧٫٨ «مين في البيت». Scratch only. Order: the urgent_relay_test chain up to 20261203190000, then
--   20261226000000_home_presence.sql ; this file.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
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
create function pg_temp.share(x text, p_on boolean) returns text language plpgsql as $$
declare r jsonb; begin perform pg_temp.me(x); r := public.zad_presence_share(p_on); return coalesce(r ->> 'reason', 'ok'); end $$;
create function pg_temp.put(x text, s text, src text) returns text language plpgsql as $$
declare r jsonb; begin perform pg_temp.me(x); r := public.zad_presence_set(s, src); return coalesce(r ->> 'reason', 'ok'); end $$;
create function pg_temp.view(x text) returns jsonb language plpgsql as $$
begin perform pg_temp.me(x); return public.zad_presence_view(); end $$;
create function pg_temp.sos(x text) returns uuid language sql as $$
  insert into public.chat_messages (family_id, sender_id, message, message_type)
  select family_id, id::text, 'طوارئ', 'SOS' from public.family_members where user_id = pg_temp.u(x) returning id $$;
create function pg_temp.home_alerts() returns text language sql as $$
  select coalesce(string_agg(right(user_id::text, 2) || case when (facts ->> 'all_asleep')::boolean then '!' else '' end, ',' order by user_id), '')
    from public.zad_voice_moments where moment = 'urgent_sos_unacked' and facts ? 'home' $$;

-- ماما a1 (admin، رأس العيلة)، بابا b2، خالو c3، يوسف d4 قاصر، غريب e6 في عيلة تانية.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','b2','c3','d4','e6']) x;
insert into public.family_members (family_id, user_id, alias, role, member_kind, created_at)
select ('f0000000-0000-0000-0000-00000000000' || f)::uuid, pg_temp.u(x), n, r, k, now() - make_interval(days => d)
  from (values (1, 'a1', 'ماما', 'admin', 'parent', 9), (1, 'b2', 'بابا', 'member', 'spouse', 8),
               (1, 'c3', 'خالو', 'member', 'relative', 7), (1, 'd4', 'يوسف', 'child', 'child', 6),
               (2, 'e6', 'غريب', 'admin', 'parent', 9)) v(f, x, n, r, k, d);
insert into public.zad_users (id) select pg_temp.u(x) from unnest(array['a1','b2','c3','d4','e6']) x;
select pg_temp.waking(x) from unnest(array['a1','b2','c3','d4','e6']) x;

-- مقفول افتراضياً، والطفل مالوش صف.
select pg_temp.check(pg_temp.put('b2', 'home', 'wifi') = 'not_shared', 'off by default');
select pg_temp.check(pg_temp.share('d4', true) = 'minor_not_allowed', 'no child sharing');
select pg_temp.check(pg_temp.put('d4', 'home', 'manual') = 'minor_not_allowed', 'no child state');
select pg_temp.check(not (pg_temp.view('d4') ->> 'eligible')::boolean, 'child not offered');

-- واي فاي البيت: رأس العيلة بس.
select pg_temp.me('b2');
select pg_temp.check(public.zad_presence_wifi_set(repeat('s', 32), repeat('a', 64)) ->> 'reason' = 'head_only', 'head only');
select pg_temp.me('a1');
select pg_temp.check((public.zad_presence_wifi_set(repeat('s', 32), repeat('a', 64)) ->> 'ok')::boolean, 'head saves it');
select pg_temp.check(pg_temp.view('c3') #>> '{wifi,hash}' = repeat('a', 64), 'adults of the home read the salted hash');
select pg_temp.check(pg_temp.view('e6') -> 'wifi' = 'null'::jsonb, 'another home reads nothing of it');

select pg_temp.check(pg_temp.share('b2', true) = 'ok' and pg_temp.put('b2', 'home', 'wifi') = 'ok', 'share and set');
select pg_temp.check(pg_temp.view('c3') #>> '{members,0,state}' = 'home', 'the family sees it');
select pg_temp.check(pg_temp.view('e6') -> 'members' = '[]'::jsonb, 'a stranger does not');

-- RLS: نفس العيلة وهو مشارك بس.
set role authenticated;
select pg_temp.me('c3');
select pg_temp.check((select count(*) from public.zad_home_presence) = 1, 'rls family');
select pg_temp.me('e6');
select pg_temp.check((select count(*) from public.zad_home_presence) = 0, 'rls stranger');
select pg_temp.me('d4');
select pg_temp.check((select count(*) from public.zad_home_presence) = 0, 'rls child');
reset role;

-- قديم أكتر من ١٤ ساعة = مش معروف.
update public.zad_home_presence set updated_at = now() - interval '15 hours';
select pg_temp.check(public.zad_presence_effective(pg_temp.u('b2')) is null, 'stale is unknown');
select pg_temp.check(public.zad_home_awake_adult('f0000000-0000-0000-0000-000000000001', null) is null, 'stale not routed');

-- من غير حد معروف في البيت: النداء زي النهارده.
select pg_temp.sos('a1');
select pg_temp.check(pg_temp.home_alerts() = '', 'unknown: nothing added');

-- بابا في البيت وصاحي ⇒ فوراً ليه، ومرة واحدة.
select pg_temp.put('b2', 'home', 'wifi');
select pg_temp.sos('a1');
select pg_temp.check(pg_temp.home_alerts() = 'b2', 'the awake adult at home, at once');
select pg_temp.sos('a1');
select pg_temp.check(pg_temp.home_alerts() = 'b2', 'not repeated');
-- الاحتياطي بعد ١٥ دقيقة لسه شغال.
update public.chat_messages set created_at = now() - interval '16 minutes';
update public.zad_voice_moments set facts = facts || jsonb_build_object('scheduled_at', now() - interval '16 minutes') where facts ? 'home';
select pg_temp.check(public.zad_enqueue_sos_unacked() = 1, 'the backup is not swallowed');

-- كل اللي في البيت نايمين ⇒ رأس العيلة.
delete from public.zad_voice_moments;
select pg_temp.sleeping('b2');
select pg_temp.sos('c3');
select pg_temp.check(pg_temp.home_alerts() = 'a1!', 'all asleep: the head');

-- السكر: المتابعة لمستلمها زي ما هي + المرافق المختار الصاحي في البيت بس.
delete from public.zad_voice_moments;
select pg_temp.waking('b2');
select pg_temp.share('c3', true);
select pg_temp.put('c3', 'home', 'manual');
insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
select pg_temp.u(x), 'urgent_glucose_check', jsonb_build_object('patient_user_id', pg_temp.u('d4'), 'alert_id', 'x'), 'glucose:x'
  from unnest(array['a1','b2']) x;
insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key) values (pg_temp.u('a1'), 'urgent_glucose_unacked',
  jsonb_build_object('patient_user_id', pg_temp.u('d4'), 'alert_id', 'x'), 'glucose_unacked:x');
select pg_temp.check((select string_agg(right(user_id::text, 2), ',' order by user_id) from public.zad_voice_moments where moment = 'urgent_glucose_unacked') = 'a1,b2',
  'the original stays, the chosen one at home is added, c3 (not chosen) is not');

-- الخلفية: مفيش واي فاي ⇒ مش معروف، للي من الواي فاي بس.
select pg_temp.check(public.zad_presence_wifi_gone(pg_temp.u('b2')) = 1, 'wifi gone');
select pg_temp.check(public.zad_presence_effective(pg_temp.u('b2')) is null, 'unknown, not away');
select pg_temp.check(public.zad_presence_wifi_gone(pg_temp.u('c3')) = 0, 'a manual state stays');

-- القفل بيمسح، والخروج من العيلة بيمسح.
select pg_temp.share('c3', false);
select pg_temp.check((select count(*) from public.zad_home_presence where user_id = pg_temp.u('c3')) = 0, 'off erases');
delete from public.family_members where user_id = pg_temp.u('b2');
select pg_temp.check((select count(*) from public.zad_home_presence) = 0, 'leaving erases');
\echo home_presence_test: all checks passed
