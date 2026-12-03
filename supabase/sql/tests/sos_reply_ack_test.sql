-- E29: رد بالغ تاني في الشات = تأكيد. بعد سلسلة sos_unacked_test + 20261203030000.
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

create function pg_temp.reply(x int, p_from text, p_min int, p_type text default 'TEXT') returns void language sql as $$
  select pg_temp.sos(x, p_from, p_min, p_type) $$;

-- بالغ تاني رد: مفيش تصعيد.
begin;
select pg_temp.sos(1, 'a1', 16);
select pg_temp.reply(2, 'b2', 10);
select pg_temp.check(zad_enqueue_sos_unacked() = 0, 'adult reply stops it');
rollback;

-- مش رد: صاحب النداء، قاصر، بالغ من عيلة تانية، رسالة قبل النداء، تصويت، ونداء SOS تاني.
begin;
select pg_temp.sos(1, 'a1', 16);
select pg_temp.reply(2, 'b2', 20);
select pg_temp.reply(3, 'a1', 12);
select pg_temp.reply(4, 'd4', 11);
select pg_temp.reply(5, 'e6', 10);
select pg_temp.reply(6, 'c3', 9, 'POLL');
insert into public.chat_messages (family_id, sender_id, message, message_type)
select family_id, 'zad_ai', 'تصويت', 'TEXT' from public.chat_messages where id = pg_temp.msg(1);
select pg_temp.check(not exists (select 1 from public.zad_sos_acks), 'none of these acknowledges');
select pg_temp.check(zad_enqueue_sos_unacked() = 1, 'still escalates');
rollback;

-- رد بعد ما اتحط التصعيد وقبل ما يتبعت: مايتبعتش.
begin;
select pg_temp.sos(1, 'a1', 16);
select pg_temp.check(zad_enqueue_sos_unacked() = 1, 'queued');
select pg_temp.reply(2, 'c3', 0, 'IMAGE');
select pg_temp.check(not pg_temp.relevant(), 'reply before delivery: not sent');
rollback;
