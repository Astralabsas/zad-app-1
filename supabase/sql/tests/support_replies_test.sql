-- الدعم في شات الأدمن والتحويل الحي (20261206100000). Scratch database only:
--   psql < supabase/sql/tests/support_replies_test.sql
-- Proves: every new ticket and customer message calls the bot and a failing call loses nothing; one live
-- handoff per account, closed by the customer, the admin or 3 idle hours; an admin reply lands once per
-- admin message; a client reads only its own messages and cannot call the server functions.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role; end if;
end $$;

create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.uid', true), '')::uuid $$;
grant usage on schema auth to authenticated;
create table public.zad_support_tickets (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null, message text not null, conversation jsonb, app_version text, device text,
  status text not null default 'open');
create table public.app_notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, title varchar not null, message text not null);
create schema net;
create table public._posts (url text, body jsonb, secret text);
create function net.http_post(url text, headers jsonb, body jsonb, timeout_milliseconds int) returns bigint language plpgsql as $$
begin
  if current_setting('test.net_down', true) = '1' then raise exception 'net down'; end if;
  insert into public._posts values (url, body, headers ->> 'X-Realtime-Push-Secret');
  return 1;
end $$;
create function public.zad_cron_secret(p_name text) returns text language sql as $$ select 's' $$;

\i supabase/migrations/20261206100000_support_replies.sql

insert into auth.users values ('11111111-1111-4111-8111-111111111111'), ('22222222-2222-4222-8222-222222222222');

do $$
declare
  u constant uuid := '11111111-1111-4111-8111-111111111111';
  t uuid; t2 uuid; l uuid; r jsonb;
begin
  insert into zad_support_tickets (user_id, subject, message) values (u, 'البنك', 'مش بيقرا') returning id into t;
  assert (select count(*) from _posts where url like '%job=support_ticket' and body ->> 'id' = t::text and secret = 's') = 1,
    'a new ticket calls the bot once';

  perform set_config('test.net_down', '1', true);
  insert into zad_support_tickets (user_id, subject, message) values (u, 'تاني', 'x') returning id into t2;
  assert exists (select 1 from zad_support_tickets where id = t2), 'a failing call never loses the ticket';
  perform set_config('test.net_down', '', true);

  r := public.zad_support_reply(-100, 7, t, '  اتصلحت  ');
  assert r ->> 'ok' = 'true' and r ->> 'user_id' = u::text and r ->> 'subject' = 'البنك' and r ->> 'live' = 'false', r::text;
  assert public.zad_support_reply(-100, 7, t, 'اتصلحت') ->> 'reason' = 'duplicate', 'redelivered update';
  assert (select count(*) from app_notifications where user_id = u and message like '%البنك%اتصلحت') = 1, 'one app notification';
  assert (select count(*) from zad_support_messages where ticket_id = t and sender = 'agent' and body = 'اتصلحت') = 1, 'one message';
  assert (select status from zad_support_tickets where id = t) = 'answered', 'answered';
  assert (select count(*) from _posts where url like '%job=support_message') = 0, 'agent replies are not relayed back';
  assert public.zad_support_reply(-100, 8, gen_random_uuid(), 'x') ->> 'reason' = 'no_ticket', 'unknown ticket';
  assert public.zad_support_reply(-100, 9, t, '   ') ->> 'reason' = 'bad_body', 'empty';
  assert public.zad_support_reply(-100, 9, t, repeat('a', 3501)) ->> 'reason' = 'bad_body', 'too long';

  -- التحويل الحي
  assert public.zad_support_live(u) is null and public.zad_support_say(u, 'x', 'app') ->> 'reason' = 'not_live', 'nothing open';
  r := public.zad_support_open_live(u, 'telegram', null);
  l := (r ->> 'ticket_id')::uuid;
  assert r ->> 'already' = 'false' and public.zad_support_live(u) ->> 'channel' = 'telegram', r::text;
  r := public.zad_support_open_live(u, 'app', null);
  assert r ->> 'already' = 'true' and (r ->> 'ticket_id')::uuid = l and r ->> 'channel' = 'telegram', 'one per account: ' || r::text;
  perform public.zad_support_say(u, 'ألو', 'telegram', 'tg:5');
  perform public.zad_support_say(u, 'ألو', 'telegram', 'tg:5');
  assert (select count(*) from zad_support_messages where ticket_id = l and sender = 'customer') = 1, 'one per client key';
  assert (select count(*) from _posts where url like '%job=support_message') = 1, 'a customer message calls the bot';

  assert public.zad_support_close(l, 'admin') ->> 'channel' = 'telegram', 'admin closes';
  assert public.zad_support_close(l, 'admin') ->> 'reason' = 'not_live', 'once';
  assert public.zad_support_live(u) is null, 'closed';
  assert (select count(*) from zad_support_messages where ticket_id = l and sender = 'system' and via = 'admin') = 1, 'told once';

  -- الخاملة بتتقفل لوحدها، من الكرون ومن أول رسالة
  l := (public.zad_support_open_live(u, 'app', 'محتاج حد') ->> 'ticket_id')::uuid;
  update zad_support_tickets set live_last_at = now() - interval '2 hours 59 minutes' where id = l;
  assert public.zad_support_close_stale() = 0, 'still fresh';
  update zad_support_tickets set live_last_at = now() - interval '3 hours 1 minute' where id = l;
  assert public.zad_support_say(u, 'متأخر', 'app') ->> 'reason' = 'not_live', 'a stale handoff swallows nothing';
  assert (select count(*) from zad_support_messages where ticket_id = l and sender = 'system' and via = 'idle') = 1, 'told';

  assert not has_function_privilege('authenticated', 'public.zad_support_reply(bigint,bigint,uuid,text)', 'execute'), 'no client reply';
  assert not has_function_privilege('authenticated', 'public.zad_support_say(uuid,text,text,text)', 'execute'), 'no say for another';
  assert not has_function_privilege('authenticated', 'public.zad_support_open_live(uuid,text,text,jsonb)', 'execute'), 'no open for another';
  assert not has_function_privilege('authenticated', 'public.zad_support_close(uuid,text)', 'execute'), 'no close';
  assert not has_function_privilege('anon', 'public.zad_support_my_start(jsonb)', 'execute'), 'no anon';
  assert has_function_privilege('service_role', 'public.zad_support_reply(bigint,bigint,uuid,text)', 'execute'), 'bot replies';
  assert not has_table_privilege('authenticated', 'public.zad_support_replies', 'select'), 'admin chat id hidden';
  assert not has_table_privilege('authenticated', 'public.zad_support_messages', 'insert'), 'writes through rpc';
end $$;

-- التطبيق: كل واحد بيشوف ويقفل بتاعه بس.
set test.uid = '11111111-1111-4111-8111-111111111111';
set role authenticated;
do $$
begin
  assert public.zad_support_my_start('[{"text":"سؤال","isUser":true}]') ->> 'ok' = 'true', 'start';
  assert public.zad_support_my_state() ->> 'channel' = 'app', 'state';
  assert public.zad_support_my_say('أهلا', 'k1') ->> 'ok' = 'true', 'say';
  assert (select count(*) from zad_support_messages where body = 'أهلا') = 1, 'reads own';
end $$;
set test.uid = '22222222-2222-4222-8222-222222222222';
do $$
begin
  assert (select count(*) from zad_support_messages) = 0, 'never another account''s';
  assert public.zad_support_my_state() is null, 'no state';
  assert public.zad_support_my_end() ->> 'reason' = 'not_live', 'cannot end another''s';
end $$;
set test.uid = '11111111-1111-4111-8111-111111111111';
do $$
begin
  assert public.zad_support_my_end() ->> 'ok' = 'true', 'end';
  assert public.zad_support_my_state() is null, 'ended';
end $$;
reset role;

\echo 'support replies: all checks passed'
