-- إعلان المكافأة من غير نوع بيدّي اللي خلص فعلاً (20261231998000_ad_reward_infers_kind): الرسايل لسه فيها والنص خلص ⇒ نص، وإلا سلّم الشات؛ الصوت بنوع صريح بس؛ والنوع المكتوب صراحة بيفضل زي ما هو. القواعد التانية (الطفل، المشترك، فاصل الدقيقة) ماتغيرتش.
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/ad_reward_infers_kind_test.sql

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
\i supabase/migrations/20261231500000_text_ai_allowance.sql
\i supabase/migrations/20261231998000_ad_reward_infers_kind.sql

create or replace function pg_temp.as_service() returns void language sql as $$
  select set_config('request.jwt.claims', '{"role":"service_role"}', false) $$;

begin;
do $$
declare
  a uuid := gen_random_uuid();  -- voice exhausted, chat left: never inferred as voice
  b uuid := gen_random_uuid();  -- chat left, text exhausted: text
  c uuid := gen_random_uuid();  -- nothing exhausted: ladder
  d uuid := gen_random_uuid();  -- explicit kind wins
  e uuid := gen_random_uuid();  -- text exhausted but already has a bonus
  f uuid := gen_random_uuid();  -- chat exhausted AND text exhausted: chat ladder
  g jsonb;
begin
  insert into auth.users (id) values (a), (b), (c), (d), (e), (f);
  perform pg_temp.as_service();
  perform zad_entitlement_status(a); perform zad_entitlement_status(b); perform zad_entitlement_status(c);
  perform zad_entitlement_status(d); perform zad_entitlement_status(e); perform zad_entitlement_status(f);
  update zad_entitlements set voice_left = 0, chat_left = 3 where user_id = a;
  update zad_entitlements set voice_left = 3, chat_left = 3 where user_id in (b, c, d, e);
  update zad_entitlements set voice_left = 3, chat_left = 0 where user_id = f;
  insert into zad_text_ai_usage (user_id, used) values (b, 40), (e, 45), (f, 50);
  update zad_entitlements set text_bonus = 7 where user_id = e;

  g := zad_ad_reward_grant(a, null);
  assert (g->>'granted')::boolean and g->'kind' = 'null'::jsonb, format('voice is never inferred: %s', g);
  assert (select kind from zad_ad_grants where user_id = a) is null, 'ladder grant keeps a null kind';

  g := zad_ad_reward_grant(b, null);
  assert (g->>'granted')::boolean and g->>'kind' = 'text' and (g->>'reward_text')::int = 10, format('text: %s', g);
  assert (select text_bonus from zad_entitlements where user_id = b) = 10, 'bonus added';
  assert (select kind from zad_ad_grants where user_id = b) = 'text', 'inferred text is recorded';

  g := zad_ad_reward_grant(c, null);
  assert (g->>'granted')::boolean and g->'kind' = 'null'::jsonb and (g->>'reward')::int > 0, format('ladder: %s', g);

  g := zad_ad_reward_grant(d, 'chat');
  assert (g->>'granted')::boolean and g->>'kind' = 'chat', format('explicit: %s', g);

  g := zad_ad_reward_grant(e, null);
  assert g->'kind' = 'null'::jsonb, format('has a bonus already: %s', g);

  g := zad_ad_reward_grant(f, null);
  assert (g->>'granted')::boolean and g->'kind' = 'null'::jsonb, format('chat out wins over text: %s', g);

  g := zad_ad_reward_grant(d, 'voice');
  assert not (g->>'granted')::boolean and g->>'reason' = 'too_fast', 'gap holds';
  update zad_ad_grants set granted_at = now() - interval '61 seconds' where user_id = d;
  g := zad_ad_reward_grant(d, 'voice');
  assert (g->>'granted')::boolean and g->>'kind' = 'voice' and (g->>'reward_voice')::int = 1, format('explicit voice: %s', g);

  -- the 60 s gap still holds without a kind.
  g := zad_ad_reward_grant(b, null);
  assert not (g->>'granted')::boolean and g->>'reason' = 'too_fast', format('gap: %s', g);
end $$;
rollback;

\echo ad_reward_infers_kind_test: ok
