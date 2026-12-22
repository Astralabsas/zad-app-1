-- 20261233400000: scrub old notification text, expire stale life events, forget clears reads + notification cards.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000a');

-- 1) retention
insert into public.zad_notification_ingest_events (id, user_id, dedupe_hash, package_name, title, body, created_at) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 'old', 'com.bank', 'T', 'B', now() - interval '31 days'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-00000000000a', 'new', 'com.bank', 'T', 'B', now() - interval '2 days');
select pg_temp.check(public.zad_scrub_old_notification_text() = 1, 'one old row scrubbed');
select pg_temp.check((select title is null and body = '' and dedupe_hash = 'old' and status = 'received' from public.zad_notification_ingest_events where id = 'dddddddd-0000-0000-0000-000000000001'), 'old row scrubbed, hash and status kept');
select pg_temp.check((select title = 'T' and body = 'B' from public.zad_notification_ingest_events where id = 'dddddddd-0000-0000-0000-000000000002'), 'recent row untouched');
select pg_temp.check(public.zad_scrub_old_notification_text() = 0, 'scrub is idempotent');

-- 2) life-event expiry
insert into public.zad_life_events (id, user_id, title, event_at, created_at, status) values
  ('eeeeeeee-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 'old open', now() - interval '15 days', now() - interval '20 days', 'proposed'),
  ('eeeeeeee-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-00000000000a', 'old confirmed', now() - interval '15 days', now() - interval '20 days', 'confirmed'),
  ('eeeeeeee-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-00000000000a', 'recent open', now() - interval '3 days', now() - interval '5 days', 'proposed'),
  ('eeeeeeee-0000-0000-0000-000000000004', 'aaaaaaaa-0000-0000-0000-00000000000a', 'no time, old', null, now() - interval '31 days', 'proposed'),
  ('eeeeeeee-0000-0000-0000-000000000005', 'aaaaaaaa-0000-0000-0000-00000000000a', 'no time, new', null, now() - interval '10 days', 'proposed');
insert into public.zad_insights (user_id, dedupe_key) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'life_event_eeeeeeee-0000-0000-0000-000000000001'),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'life_event_eeeeeeee-0000-0000-0000-000000000002');
select pg_temp.check(public.zad_expire_stale_life_events() = 2, 'two stale open events expire');
select pg_temp.check((select status = 'expired' and decided_at is not null from public.zad_life_events where id = 'eeeeeeee-0000-0000-0000-000000000001'), 'old open expired');
select pg_temp.check((select status = 'confirmed' from public.zad_life_events where id = 'eeeeeeee-0000-0000-0000-000000000002'), 'confirmed never expires');
select pg_temp.check((select status = 'proposed' from public.zad_life_events where id in ('eeeeeeee-0000-0000-0000-000000000003', 'eeeeeeee-0000-0000-0000-000000000005') group by true), 'recent stay open');
select pg_temp.check((select status = 'expired' from public.zad_life_events where id = 'eeeeeeee-0000-0000-0000-000000000004'), 'no-time old event expired');
select pg_temp.check(not exists (select 1 from public.zad_insights where dedupe_key = 'life_event_eeeeeeee-0000-0000-0000-000000000001'), 'expired card removed');
select pg_temp.check(exists (select 1 from public.zad_insights where dedupe_key = 'life_event_eeeeeeee-0000-0000-0000-000000000002'), 'confirmed card kept');

-- 3) forget
insert into public.zad_notification_reads (user_id) values ('aaaaaaaa-0000-0000-0000-00000000000a');
insert into public.zad_insights (user_id, dedupe_key) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'notif_reminder_abc'),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'notif_ambiguous_abc'),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'low_stock_milk');
select set_config('request.jwt.claims', json_build_object('role', 'authenticated', 'sub', 'aaaaaaaa-0000-0000-0000-00000000000a')::text, false);
select pg_temp.check((public.zad_commit_my_intent('learned.forget', 'sh:f', '{"ingest_event_id":"dddddddd-0000-0000-0000-000000000002"}') ->> 'ok')::boolean, 'forget one notification');
select pg_temp.check(not exists (select 1 from public.zad_notification_reads), 'reads removed');
select pg_temp.check(not exists (select 1 from public.zad_insights where dedupe_key ~ '^(life_event|notif_reminder|notif_ambiguous)_'), 'notification cards removed');
select pg_temp.check(exists (select 1 from public.zad_insights where dedupe_key = 'low_stock_milk'), 'other insights kept');
