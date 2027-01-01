-- One approval card for the app and Telegram (migration 20261234330000). Scratch database only:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20260816220000_telegram_pending_tools.sql
--   psql < supabase/migrations/20261234330000_pending_card_channel.sql
--   psql < supabase/sql/tests/pending_card_channel_test.sql
--
-- Each block rolls back.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

insert into auth.users values ('00000000-0000-0000-0000-0000000000c1') on conflict do nothing;

-- An existing Telegram row keeps its chat and reads as telegram; an app row needs no chat.
begin;
do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000c1';
  tg uuid;
  app uuid;
  n int;
begin
  insert into telegram_pending_tools (user_id, chat_id, tool, input, summary)
    values (u, 77, 'set_monthly_limit', '{"amount": 5000}', 'حد الشهر 5000') returning id into tg;
  assert (select channel from telegram_pending_tools where id = tg) = 'telegram';

  insert into telegram_pending_tools (user_id, chat_id, channel, tool, input, summary)
    values (u, null, 'app', 'set_monthly_limit', '{"amount": 6000}', 'حد الشهر 6000') returning id into app;
  assert (select chat_id from telegram_pending_tools where id = app) is null;
  assert (select expires_at > now() from telegram_pending_tools where id = app);

  -- Telegram's «yes» finds both by the person, not by the chat.
  select count(*) into n from telegram_pending_tools where user_id = u and status = 'pending';
  assert n = 2, n::text;

  -- The claim happens once: a second channel's claim matches nothing.
  update telegram_pending_tools set status = 'confirmed' where id = app and status = 'pending';
  get diagnostics n = row_count;
  assert n = 1;
  update telegram_pending_tools set status = 'confirmed' where id = app and status = 'pending';
  get diagnostics n = row_count;
  assert n = 0;
end $$;
rollback;

-- A Telegram card without a chat, and an unknown channel, are refused.
begin;
do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000c1';
begin
  begin
    insert into telegram_pending_tools (user_id, chat_id, tool, summary) values (u, null, 'x', 'x');
    raise exception 'telegram row without chat was accepted';
  exception when check_violation then null;
  end;
  begin
    insert into telegram_pending_tools (user_id, chat_id, channel, tool, summary) values (u, 1, 'sms', 'x', 'x');
    raise exception 'unknown channel was accepted';
  exception when check_violation then null;
  end;
end $$;
rollback;

-- Owner-only reads still hold for app rows.
begin;
do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000c1';
begin
  insert into telegram_pending_tools (user_id, channel, tool, summary) values (u, 'app', 'x', 'x');
end $$;
grant select on public.telegram_pending_tools to authenticated;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}', true);
do $$ begin
  assert (select count(*) from telegram_pending_tools) = 0, 'another account saw an app card';
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
do $$ begin
  assert (select count(*) from telegram_pending_tools) = 1, 'the owner did not see the app card';
end $$;
reset role;
rollback;
