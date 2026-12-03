-- الإعلان بيدّي اللي خلص (20261203120000_ad_reward_by_kind): رسايل = ٥، صوت = ١، صورة = ١؛ من غير حد
-- يومي؛ فاصل الدقيقة ومنع الأطفال زي ما هم؛ من غير نوع = السلّم القديم؛ والمعاينة بتقول نفس المنحة.
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/ad_reward_by_kind_test.sql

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

create or replace function pg_temp.as_user(uid uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, false) $$;
create or replace function pg_temp.as_service() returns void language sql as $$
  select set_config('request.jwt.claims', '{"role":"service_role"}', false) $$;

begin;
do $$
declare
  u uuid := gen_random_uuid();
  old uuid := gen_random_uuid();
  kid uuid := gen_random_uuid();
  g jsonb; p jsonb;
  e zad_entitlements;
  got text[] := '{}';
  got_kind text;
begin
  insert into auth.users (id) values (u), (old), (kid);
  perform pg_temp.as_service();
  perform zad_entitlement_status(u);
  -- Everything spent.
  update zad_entitlements set chat_left = 0, voice_left = 0, scan_left = 0 where user_id = u;

  -- One ad, the kind that ran out, from the first ad of the day, and as many as are watched:
  -- forty a day of each of scan and voice and chat is far past the old nine. The previous grant
  -- is moved past the 60 s gap rather than waited for.
  foreach got_kind in array array['scan', 'voice', 'chat'] loop
    for i in 1..14 loop
      update zad_ad_grants set granted_at = now() - interval '61 seconds' where user_id = u and granted_at > now() - interval '60 seconds';
      perform pg_temp.as_user(u);
      p := zad_ad_reward_preview(got_kind);
      perform pg_temp.as_service();
      g := zad_ad_reward_grant(u, got_kind);
      assert (p->>'available')::boolean and (g->>'granted')::boolean, format('%s ad %s: %s %s', got_kind, i, p, g);
      assert g->>'reward' = case got_kind when 'chat' then '5' else '0' end
         and g->>'reward_voice' = case got_kind when 'voice' then '1' else '0' end
         and g->>'reward_images' = case got_kind when 'scan' then '1' else '0' end, format('%s ad %s: %s', got_kind, i, g);
      assert p->>'reward' = g->>'reward' and p->>'reward_voice' = g->>'reward_voice'
         and p->>'reward_images' = g->>'reward_images', format('%s preview %s: %s', got_kind, i, p);
    end loop;
  end loop;
  select * into e from zad_entitlements where user_id = u;
  assert e.chat_left = 70 and e.voice_left = 14 and e.scan_left = 14 and e.ad_image_left = 14,
    format('after 42 ads: %s', row_to_json(e));
  assert (select count(*) from zad_ad_grants where user_id = u and kind = 'scan') = 14, 'the kind is kept';

  -- The 60 s gap holds across kinds, and the preview says how long to wait.
  assert zad_ad_reward_grant(u, 'chat')->>'reason' = 'too_fast', 'gap';
  perform pg_temp.as_user(u);
  p := zad_ad_reward_preview('scan');
  assert (p->>'wait_seconds')::int between 1 and 60 and p->>'ads_today' = '42', format('wait: %s', p);
  perform pg_temp.as_service();

  -- Deep analysis is paid from messages (3), so one chat ad covers it.
  update zad_entitlements set chat_left = 0, last_free_brain_at = now() where user_id = u;
  assert not (zad_entitlement_consume(u, 'brain')->>'allowed')::boolean, 'brain with nothing';
  update zad_ad_grants set granted_at = now() - interval '61 seconds' where user_id = u and granted_at > now() - interval '60 seconds';
  assert (zad_ad_reward_grant(u, 'chat')->>'granted')::boolean, 'chat ad for brain';
  assert (zad_entitlement_consume(u, 'brain')->>'allowed')::boolean, 'brain after one ad';
  update zad_entitlements set chat_left = 70, ad_attempts_left = 70 where user_id = u;

  -- What an ad earned of one kind survives the refill.
  update zad_entitlements set cycle_reset_at = now() - interval '1 second' where user_id = u;
  perform zad_entitlement_status(u);
  select * into e from zad_entitlements where user_id = u;
  assert e.chat_left = 90 and e.voice_left = 17 and e.scan_left = 16, format('refill: %s', row_to_json(e));

  -- No kind (an old app): the ladder, to the letter, past the old nine too, and the one-argument
  -- call still resolves.
  for i in 1..11 loop
    update zad_ad_grants set granted_at = now() - interval '61 seconds' where user_id = old and granted_at > now() - interval '60 seconds';
    perform pg_temp.as_user(old);
    p := zad_ad_reward_preview();
    perform pg_temp.as_service();
    g := zad_ad_reward_grant(p_user => old);
    assert g->>'reward' = p->>'reward' and g->>'reward_images' = p->>'reward_images', format('old preview %s: %s %s', i, p, g);
    got := got || format('%s/%s/%s', g->>'reward', g->>'reward_voice', g->>'reward_images');
  end loop;
  assert got = array['5/0/0','5/1/0','5/1/1','3/0/0','3/0/0','3/0/0','3/0/0','3/0/0','3/0/0','3/0/0','3/0/0'], format('ladder: %s', got);
  assert (select count(*) from zad_ad_grants where user_id = old and kind is null) = 11, 'old grants carry no kind';

  -- A kind that does not exist grants nothing.
  update zad_ad_grants set granted_at = now() - interval '61 seconds' where user_id = old;
  assert zad_ad_reward_grant(old, 'brain')->>'reason' = 'unknown_kind', 'unknown kind';

  -- The photo safety cap: photographed today + what is still in the balance reaches 15, so no scan
  -- ad; a chat ad is untouched.
  update zad_ad_grants set granted_at = now() - interval '61 seconds' where user_id = old;
  update zad_entitlements set scan_left = 1 where user_id = old;
  insert into zad_rate_gate (user_id, bucket, day_count) values (old, 'photo_day', 14);
  assert zad_photos_today(old) = 14, 'photos today';
  assert zad_ad_reward_grant(old, 'scan')->>'reason' = 'daily_ad_cap', 'scan ad past the cap';
  perform pg_temp.as_user(old);
  assert zad_ad_reward_preview('scan')->>'reason' = 'daily_ad_cap', 'scan preview past the cap';
  assert (zad_ad_reward_preview('chat')->>'available')::boolean, 'chat preview untouched';
  perform pg_temp.as_service();

  -- A child: no ads, whatever the kind.
  insert into family_groups (id) values (kid);
  insert into family_members (family_id, user_id, role) values (kid, kid, 'child');
  assert zad_ad_reward_grant(kid, 'scan')->>'reason' = 'kids_no_ads', 'kid granted';
  perform pg_temp.as_user(kid);
  assert zad_ad_reward_preview('scan')->>'reason' = 'kids_no_ads', 'kid previewed';

  -- Only the service grants; only a signed-in customer previews.
  assert not has_function_privilege('authenticated', 'public.zad_ad_reward_grant(uuid,text)', 'execute'), 'a customer can grant';
  assert not has_function_privilege('anon', 'public.zad_ad_reward_grant(uuid,text)', 'execute'), 'anon can grant';
  assert has_function_privilege('authenticated', 'public.zad_ad_reward_preview(text)', 'execute'), 'customers cannot ask';
  assert not has_function_privilege('anon', 'public.zad_ad_reward_preview(text)', 'execute'), 'anon can ask';
end $$;
rollback;

\echo ad_reward_by_kind_test: ok
