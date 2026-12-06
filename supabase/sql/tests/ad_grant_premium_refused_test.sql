-- إعلان المكافأة مابيتمنحش لمشترك (20261231300000_ad_grant_premium_refused)؛ المجاني والمنتهي بيتمنحوا.
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/ad_grant_premium_refused_test.sql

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

create or replace function pg_temp.as_service() returns void language sql as $$
  select set_config('request.jwt.claims', '{"role":"service_role"}', false) $$;

begin;
do $$
declare
  free_u uuid := gen_random_uuid();
  plus_u uuid := gen_random_uuid();
  lapsed uuid := gen_random_uuid();
  g jsonb;
begin
  insert into auth.users (id) values (free_u), (plus_u), (lapsed);
  perform pg_temp.as_service();
  perform zad_entitlement_status(free_u);
  perform zad_entitlement_status(plus_u);
  perform zad_entitlement_status(lapsed);
  update zad_entitlements set tier = 'plus', tier_expires_at = now() + interval '30 days' where user_id = plus_u;
  update zad_entitlements set tier = 'plus', tier_expires_at = now() - interval '1 day' where user_id = lapsed;

  -- A live paid plan: refused, nothing written.
  g := zad_ad_reward_grant(plus_u, 'chat');
  assert not (g->>'granted')::boolean and g->>'reason' = 'premium_no_ads', format('plus: %s', g);
  assert (select count(*) from zad_ad_grants where user_id = plus_u) = 0, 'a grant row was written for a subscriber';

  -- Free and a lapsed plan still earn.
  g := zad_ad_reward_grant(free_u, 'chat');
  assert (g->>'granted')::boolean, format('free: %s', g);
  g := zad_ad_reward_grant(lapsed, 'chat');
  assert (g->>'granted')::boolean, format('lapsed: %s', g);
end $$;
rollback;

\echo ad_grant_premium_refused_test: ok
