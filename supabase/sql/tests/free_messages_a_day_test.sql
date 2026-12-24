-- 20261234010000_free_messages_a_day: 30 free messages a day, back at UTC midnight; voice and images still every two hours;
-- every paid plan gives more than the free one, and a running plan gets the difference once.
-- Runs after two_hour_quota_ad_ladder_test.sql (it builds the tables), 20261114010000 and the migration itself.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

-- A plan that was already running when the numbers changed.
insert into public.zad_tiers (tier, brain_monthly, scan_monthly, chat_monthly, voice_monthly, telegram_media, ads_enabled, sort_order)
  values ('starter', 0, 0, 300, -1, true, false, 1), ('pro', 0, 0, 2500, -1, true, false, 3) on conflict (tier) do nothing;
update public.zad_tiers set chat_monthly = case tier when 'free' then 20 when 'starter' then 300 when 'plus' then 1000 else 2500 end;
insert into auth.users (id) values ('00000000-0000-4000-8000-0000000000aa');
insert into public.zad_entitlements (user_id, tier, chat_left, cycle_reset_at)
  values ('00000000-0000-4000-8000-0000000000aa', 'plus', 990, now() + interval '20 days');
\i supabase/migrations/20261234010000_free_messages_a_day.sql
\i supabase/migrations/20261234010000_free_messages_a_day.sql

select set_config('request.jwt.claims', '{"role":"service_role"}', false);

begin;
do $$
declare
  u uuid := gen_random_uuid();
  midnight constant timestamptz := (date_trunc('day', now() at time zone 'utc') + interval '1 day') at time zone 'utc';
  s jsonb; c jsonb;
  e zad_entitlements;
begin
  assert (select chat_left from zad_entitlements where user_id = '00000000-0000-4000-8000-0000000000aa') = 5990,
    'a running plan gets the difference once';
  assert not exists (select 1 from zad_tiers where tier <> 'free' and chat_monthly < 31 * zad_free_quota('chat')),
    'a paid plan gives less than the free one';

  insert into auth.users (id) values (u);
  -- A free row as it was before: mid two-hour cycle, two messages left.
  insert into zad_entitlements (user_id, chat_left, cycle_reset_at) values (u, 2, now() - interval '1 second');

  s := zad_entitlement_status(u);
  assert (s->>'attempts_left')::int = 30 and (s->>'attempts_per_cycle')::int = 30, format('messages: %s', s);
  assert (s->>'next_refill_at')::timestamptz = midnight, format('back at midnight: %s', s->>'next_refill_at');
  assert (s->>'voice_free_left')::int = 3 and (s->>'images_left')::int = 2, format('voice/images: %s', s);

  -- Thirty messages, then no: the answer says when they come back.
  for i in 1..30 loop
    assert (zad_entitlement_consume(u, 'chat')->>'allowed')::boolean, format('message %s', i);
  end loop;
  c := zad_entitlement_consume(u, 'chat');
  assert not (c->>'allowed')::boolean and c->>'reason' = 'needs_ads_or_upgrade'
     and (c->>'cycle_reset_at')::timestamptz = midnight, format('message 31: %s', c);

  -- Voice still comes back after two hours, and brings no messages with it.
  for i in 1..3 loop perform zad_entitlement_consume(u, 'voice'); end loop;
  c := zad_entitlement_consume(u, 'voice');
  assert c->>'reason' = 'voice_cycle_cap'
     and (c->>'next_refill_at')::timestamptz between now() + interval '119 minutes' and now() + interval '121 minutes',
    format('voice 4: %s', c);
  update zad_entitlements set media_reset_at = now() - interval '1 second' where user_id = u;
  s := zad_entitlement_status(u);
  assert (s->>'voice_free_left')::int = 3 and (s->>'attempts_left')::int = 0, format('two hours later: %s', s);

  -- An ad opens the chat again at once, and what is left of it survives the night.
  assert (zad_ad_reward_grant(u)->>'granted')::boolean, 'ad';
  assert (zad_entitlement_consume(u, 'chat')->>'left')::int = 4, 'after the ad';
  update zad_entitlements set cycle_reset_at = now() - interval '1 second' where user_id = u;
  assert (zad_entitlement_status(u)->>'attempts_left')::int = 30 + 4, 'the next day';

  -- Up to a plan and back within the hour: the free balance starts fresh, voice and images included.
  perform zad_entitlement_consume(u, 'voice');
  perform zad_set_tier(u, 'plus', now() + interval '1 month');
  assert (select chat_left from zad_entitlements where user_id = u) = 6000, 'plus';
  perform zad_set_tier(u, 'free');
  select * into e from zad_entitlements where user_id = u;
  assert e.chat_left = 30 and e.voice_left = 3 and e.scan_left = 2 and e.cycle_reset_at = midnight,
    format('back to free: %s', row_to_json(e));
  -- The same when the plan simply ends.
  perform zad_set_tier(u, 'plus', now() + interval '1 month');
  update zad_entitlements set tier_expires_at = now() - interval '1 second' where user_id = u;
  s := zad_entitlement_status(u);
  assert s->>'tier' = 'free' and (s->>'attempts_left')::int = 30 and (s->>'images_left')::int = 2, format('plan ended: %s', s);
end $$;
rollback;

\echo free_messages_a_day_test: ok
