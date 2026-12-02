-- E29: SOS من غير تأكيد ١٥ دقيقة ⇒ بالغ تاني واحد مرة واحدة. بعد سلسلة appointment_child_test + sos_unacked_scaffold + 20261203020000.
\set ON_ERROR_STOP on
create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;

-- ماما a1 (admin)، بابا b2 (spouse)، خالو c3 (دعا الطفل)، يوسف d4 قاصر، سلمى d5 قاصرة، غريب e6 وابنه f7 في عيلة تانية.
insert into auth.users select ('a0000000-0000-0000-0000-0000000000' || x)::uuid from unnest(array['a1','b2','c3','d4','d5','e6','f7']) x;
insert into family_members (id, family_id, user_id, alias, role, member_kind, created_at, invited_by)
select ('b0000000-0000-0000-0000-0000000000' || u)::uuid, ('f0000000-0000-0000-0000-00000000000' || f)::uuid,
       ('a0000000-0000-0000-0000-0000000000' || u)::uuid, n, r, k, now() - make_interval(days => d),
       case when i is null then null else ('a0000000-0000-0000-0000-0000000000' || i)::uuid end
  from (values (1, 'a1', 'ماما', 'admin', 'parent', 9, null), (1, 'b2', 'بابا', 'member', 'spouse', 8, null),
               (1, 'c3', 'خالو', 'member', 'relative', 7, null), (1, 'd4', 'يوسف', 'child', 'child', 6, 'c3'),
               (1, 'd5', 'سلمى', 'child', 'child', 5, 'a1'), (2, 'e6', 'غريب', 'admin', 'parent', 9, null),
               (2, 'f7', 'ابنه', 'child', 'child', 8, 'e6')) v(f, u, n, r, k, d, i);

create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.msg(x int) returns uuid language sql immutable as $$ select ('c0000000-0000-0000-0000-00000000000' || x)::uuid $$;
create function pg_temp.sos(x int, p_from text, p_min int, p_type text default 'SOS') returns void language sql as $$
  insert into public.chat_messages (id, family_id, sender_id, message, message_type, created_at)
  select pg_temp.msg(x), family_id, id::text, 'طوارئ', p_type, now() - make_interval(mins => p_min)
    from public.family_members where user_id = pg_temp.u(p_from) $$;
create function pg_temp.ack(p_who text, x int) returns text language sql as $$
  select coalesce(r ->> 'reason', 'ok') from public.zad_sos_ack_core(pg_temp.u(p_who), pg_temp.msg(x)) r $$;
create function pg_temp.sent() returns int language sql as $$
  select count(*)::int from public.zad_voice_moments where moment = 'urgent_sos_unacked' $$;
create function pg_temp.told() returns uuid language sql as $$
  select user_id from public.zad_voice_moments where moment = 'urgent_sos_unacked' $$;
create function pg_temp.relevant() returns boolean language sql as $$
  select public.zad_urgent_still_relevant(user_id, moment, facts) from public.zad_voice_moments where moment = 'urgent_sos_unacked' $$;

-- قبل ١٥ دقيقة: ولا حاجة. رسالة عادية: ولا حاجة. قديمة (أكتر من ساعتين): ولا حاجة.
begin;
select pg_temp.sos(1, 'a1', 14);
select pg_temp.sos(2, 'a1', 20, 'TEXT');
select pg_temp.sos(3, 'b2', 130);
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'nothing due');
rollback;

-- بالغ بعت: بالغ واحد تاني، مرة واحدة، باسم اللي بعت، ومش هو.
begin;
select pg_temp.sos(1, 'a1', 16);
select pg_temp.check(zad_enqueue_sos_unacked() = 1, 'escalated');
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'once');
select pg_temp.check(pg_temp.told() = pg_temp.u('b2'), 'the spouse, not the sender');
select pg_temp.check((select facts ->> 'sender_name' = 'ماما' and facts ->> 'message_id' = pg_temp.msg(1)::text
  and facts ->> 'scheduled_at' is not null from zad_voice_moments where moment = 'urgent_sos_unacked'), 'facts');
select pg_temp.check(pg_temp.relevant(), 'relevant');
select pg_temp.check(not zad_urgent_still_relevant(pg_temp.u('a1'), moment, facts), 'never the sender') from zad_voice_moments where moment = 'urgent_sos_unacked';
select pg_temp.check(pg_temp.ack('b2', 1) = 'ok', 'the notified adult acknowledges');
select pg_temp.check(not pg_temp.relevant(), 'acked before delivery: not sent');
rollback;

-- القاصر: SOS بتاعه بيتحسب، والبديل اللي دعاه الأول.
begin;
select pg_temp.sos(1, 'd4', 16);
select pg_temp.check(zad_enqueue_sos_unacked() = 1 and pg_temp.told() = pg_temp.u('c3'), 'minor: the inviter');
rollback;

-- مين ينفع يأكد: بالغ في نفس العيلة غير اللي بعت. والتأكيد بيوقف التصعيد.
begin;
select pg_temp.sos(1, 'd4', 16);
select pg_temp.check(pg_temp.ack('d4', 1) = 'not_allowed', 'sender refused');
select pg_temp.check(pg_temp.ack('d5', 1) = 'not_allowed', 'minor refused');
select pg_temp.check(pg_temp.ack('e6', 1) = 'not_allowed', 'other family refused');
select pg_temp.check(pg_temp.ack('a1', 9) = 'not_found', 'unknown message');
select pg_temp.check(zad_enqueue_sos_unacked() = 1, 'refused acks do not stop it');
delete from zad_voice_moments;
select pg_temp.check(pg_temp.ack('a1', 1) = 'ok' and pg_temp.ack('a1', 1) = 'ok', 'adult, idempotent');
select pg_temp.check((select count(*) = 1 from zad_sos_acks), 'one row');
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'acked: no escalation');
rollback;

-- ضغطات ورا بعض = إخطار واحد، حتى بعد ما نافذة التانية تيجي. والتأكيد بيشمل اللي قبلها بس.
begin;
select pg_temp.sos(1, 'd4', 17);
select pg_temp.sos(2, 'd4', 16);
select pg_temp.check(zad_enqueue_sos_unacked() = 1, 'burst: one');
select pg_temp.check((select facts ->> 'message_id' = pg_temp.msg(1)::text from zad_voice_moments where moment = 'urgent_sos_unacked'), 'the first of the burst');
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'burst: still one');
delete from zad_voice_moments;
select pg_temp.check(pg_temp.ack('a1', 2) = 'ok', 'ack the latest');
select pg_temp.check((select count(*) = 2 from zad_sos_acks), 'covers the earlier one');
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'all covered');
delete from zad_sos_acks;
select pg_temp.check(pg_temp.ack('a1', 1) = 'ok', 'ack the older one');
select pg_temp.check((select count(*) = 1 from zad_sos_acks), 'an older ack does not cover a newer call');
select pg_temp.check(zad_enqueue_sos_unacked() = 1, 'the newer one still escalates');
rollback;

-- مفيش بالغ تاني: ولا حاجة.
begin;
select pg_temp.sos(1, 'e6', 16);
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'no other adult');
select pg_temp.sos(2, 'f7', 16);
select pg_temp.check(zad_enqueue_sos_unacked() = 1 and pg_temp.told() = pg_temp.u('e6'), 'the only adult, for the minor');
rollback;

-- تليجرام: التأكيد من لحظة المستلم نفسه بس.
begin;
select pg_temp.sos(1, 'a1', 16);
select zad_enqueue_sos_unacked();
select pg_temp.check((select (zad_sos_ack_service(pg_temp.u('c3'), id) ->> 'reason') = 'not_found' from zad_voice_moments where moment = 'urgent_sos_unacked'), 'someone else''s moment');
select pg_temp.check((select r ->> 'ok' = 'true' and r ->> 'name' = 'ماما' from zad_voice_moments v, zad_sos_ack_service(v.user_id, v.id) r where v.moment = 'urgent_sos_unacked'), 'own moment');
select pg_temp.check((select user_id = pg_temp.u('b2') from zad_sos_acks), 'recorded as the notified adult');
rollback;

-- التطبيق: الدالة باسم صاحب الجلسة، والقراية للعيلة بس، ومفيش كتابة مباشرة.
begin;
select pg_temp.sos(1, 'd4', 1);
select set_config('request.jwt.claim.sub', pg_temp.u('b2')::text, true);
set local role authenticated;
select pg_temp.check((public.zad_sos_ack('c0000000-0000-0000-0000-000000000001') ->> 'ok')::boolean, 'rpc');
select pg_temp.check((select count(*) = 1 from public.zad_sos_acks), 'family reads it');
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-0000000000e6', true);
select pg_temp.check((select count(*) = 0 from public.zad_sos_acks), 'other family reads nothing');
do $$ begin
  insert into public.zad_sos_acks (message_id, user_id, family_id)
  values ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-0000000000e6', 'f0000000-0000-0000-0000-000000000001');
  raise exception 'FAILED: direct insert';
exception when insufficient_privilege then null; end $$;
do $$ begin
  perform public.zad_sos_ack_core('a0000000-0000-0000-0000-0000000000b2', 'c0000000-0000-0000-0000-000000000001');
  raise exception 'FAILED: core is not for clients';
exception when insufficient_privilege then null; end $$;
rollback;

\echo sos_unacked_test: ok
