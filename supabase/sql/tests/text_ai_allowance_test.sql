-- حصة الأكشنات النصية (20261231400000_text_ai_allowance): المجاني حد يومي + رصيد إعلان، المشترك مفتوح، والرجوع.
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/text_ai_allowance_test.sql

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create table if not exists public.zad_tiers (
  tier text primary key, brain_monthly int not null, scan_monthly int not null,
  chat_monthly int not null, voice_monthly int not null,
  telegram_media boolean not null default false, ads_enabled boolean not null default true,
  sort_order int not null default 0);
create table if not exists public.zad_entitlements (
  user_id uuid primary key, tier text not null default 'free', tier_expires_at timestamptz,
  brain_left int not null default 0, scan_left int not null default 0, chat_left int not null default 0,
  voice_left int not null default 0, cycle_reset_at timestamptz not null default now(),
  last_free_brain_at timestamptz, ad_watch_count int not null default 0,
  brain_session_expires_at timestamptz, updated_at timestamptz not null default now(),
  media_pass_expires_at timestamptz, purchase_token text);
create table if not exists public.zad_ad_grants (
  id bigint generated always as identity primary key, user_id uuid not null, granted_at timestamptz not null default now());
alter table public.zad_users add column if not exists country text;
create table if not exists public.zad_rate_gate (
  user_id uuid not null, bucket text not null, minute_start timestamptz not null default now(),
  minute_count int not null default 0, day date not null default (now() at time zone 'utc')::date,
  day_count int not null default 0, primary key (user_id, bucket));
insert into public.zad_tiers values ('free', 0, 0, 5, -1, false, true, 0), ('plus', 0, 0, 1000, -1, true, false, 2)
  on conflict do nothing;

create or replace function public.zad_week_start(p_at timestamptz, p_tz text) returns timestamptz
language sql stable as $$ select date_trunc('week', p_at at time zone p_tz) at time zone p_tz $$;

\i supabase/migrations/20261012010000_free_refill_five_hours.sql
\i supabase/migrations/20261012020000_one_attempts_balance.sql
\i supabase/migrations/20261012050000_ad_reward_by_country.sql
\i supabase/migrations/20261012100000_ad_attempts_survive_refill.sql
\i supabase/migrations/20261013120000_ad_reward_preview.sql
\i supabase/migrations/20261028010000_three_ads_one_attempt.sql
\i supabase/migrations/20261028020000_three_voice_questions_a_day.sql
\i supabase/migrations/20261103230000_free_voice_six.sql
\i supabase/migrations/20261110210000_two_hour_quota_ad_ladder.sql
\i supabase/migrations/20261203120000_ad_reward_by_kind.sql
\i supabase/migrations/20261231300000_ad_grant_premium_refused.sql
\i supabase/migrations/20261231400000_text_ai_allowance.sql

create or replace function pg_temp.as_service() returns void language sql as $$
  select set_config('request.jwt.claims', '{"role":"service_role"}', false) $$;

begin;
do $$
declare
  free_u uuid := gen_random_uuid();
  plus_u uuid := gen_random_uuid();
  lapsed uuid := gen_random_uuid();
  kid uuid := gen_random_uuid();
  g jsonb;
  chat_before int;
begin
  insert into auth.users (id) values (free_u), (plus_u), (lapsed), (kid);
  perform pg_temp.as_service();
  perform zad_entitlement_status(free_u);
  perform zad_entitlement_status(plus_u);
  perform zad_entitlement_status(lapsed);
  perform zad_entitlement_status(kid);
  update zad_entitlements set tier = 'plus', tier_expires_at = now() + interval '30 days' where user_id = plus_u;
  update zad_entitlements set tier = 'plus', tier_expires_at = now() - interval '1 day' where user_id = lapsed;

  -- The free allowance: three a day here (the server passes 40), the fourth is refused.
  for i in 1..3 loop
    g := zad_text_ai_take(free_u, 3);
    assert (g->>'allowed')::boolean and g->>'reason' = 'free', format('free take %s: %s', i, g);
  end loop;
  g := zad_text_ai_take(free_u, 3);
  assert not (g->>'allowed')::boolean and g->>'reason' = 'text_daily_cap', format('4th: %s', g);

  -- A failed action gives its free request back.
  perform zad_text_ai_refund(free_u, 'free');
  g := zad_text_ai_take(free_u, 3);
  assert (g->>'allowed')::boolean and g->>'reason' = 'free', format('after refund: %s', g);
  g := zad_text_ai_take(free_u, 3);
  assert not (g->>'allowed')::boolean, 'refund gave back more than one';

  -- The rewarded ad (kind text) pays ten requests and leaves the other balances alone.
  chat_before := (select chat_left from zad_entitlements where user_id = free_u);
  g := zad_ad_reward_grant(free_u, 'text');
  assert (g->>'granted')::boolean and (g->>'reward_text')::int = 10 and (g->>'text_left')::int = 10, format('grant: %s', g);
  assert (select chat_left from zad_entitlements where user_id = free_u) = chat_before, 'a text ad changed the chat balance';
  g := zad_text_ai_take(free_u, 3);
  assert (g->>'allowed')::boolean and g->>'reason' = 'bonus' and (g->>'text_left')::int = 9, format('bonus take: %s', g);
  perform zad_text_ai_refund(free_u, 'bonus');
  assert (select text_bonus from zad_entitlements where user_id = free_u) = 10, 'bonus refund';

  -- Out of free and out of bonus: refused until the next ad.
  update zad_entitlements set text_bonus = 0 where user_id = free_u;
  g := zad_text_ai_take(free_u, 3);
  assert not (g->>'allowed')::boolean and g->>'reason' = 'text_daily_cap', format('empty: %s', g);

  -- A live paid plan is never limited and leaves no usage row.
  for i in 1..60 loop
    g := zad_text_ai_take(plus_u, 3);
    assert (g->>'allowed')::boolean and g->>'reason' = 'premium', format('plus take %s: %s', i, g);
  end loop;
  assert not exists (select 1 from zad_text_ai_usage where user_id = plus_u), 'a subscriber was counted';

  -- A lapsed plan counts as free.
  for i in 1..3 loop perform zad_text_ai_take(lapsed, 3); end loop;
  g := zad_text_ai_take(lapsed, 3);
  assert not (g->>'allowed')::boolean, 'lapsed plan was unlimited';

  -- Not callable as a customer, and a child earns no ad reward.
  perform set_config('request.jwt.claims', json_build_object('sub', free_u, 'role', 'authenticated')::text, false);
  g := zad_text_ai_take(free_u, 3);
  assert not (g->>'allowed')::boolean and g->>'reason' = 'forbidden', format('customer call: %s', g);
  perform pg_temp.as_service();
  insert into family_members (user_id, role) values (kid, 'child');
  g := zad_ad_reward_grant(kid, 'text');
  assert not (g->>'granted')::boolean and g->>'reason' = 'kids_no_ads', format('kid: %s', g);
end $$;
rollback;

\echo text_ai_allowance_test: ok
