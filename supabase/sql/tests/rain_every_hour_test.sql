-- المطر ليل ونهار كل ٣ ساعات (migrations 20261202180000, 20261234040000), on a scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/rain_soon_scaffold.sql
--   psql < supabase/migrations/20261115010000_rain_soon.sql
--   psql < supabase/migrations/20261202180000_rain_every_hour.sql
--   psql < supabase/migrations/20261234040000_voice_and_home_state_pace.sql
--   psql < supabase/sql/tests/rain_every_hour_test.sql
--
-- Raises on the first failed check; each passing one prints "ok:".

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
\o /dev/null
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;

-- ٠١:١٥ UTC = ٣:١٥ الفجر في القاهرة.
\set night '''2026-11-15 01:15:00+00'''

insert into auth.users (id, last_sign_in_at) values
  ('00000000-0000-0000-0000-0000000000a1', :night::timestamptz - interval '1 day'),  -- نشط
  ('00000000-0000-0000-0000-0000000000b1', :night::timestamptz - interval '1 day'),  -- مسافر
  ('00000000-0000-0000-0000-0000000000c1', :night::timestamptz - interval '1 day'),  -- طفل
  ('00000000-0000-0000-0000-0000000000d1', :night::timestamptz - interval '1 day');  -- مايتوصلوش
insert into public.zad_users (id, currency, country, travel_country) values
  ('00000000-0000-0000-0000-0000000000a1', 'EGP', 'EG', null),
  ('00000000-0000-0000-0000-0000000000b1', 'EGP', 'EG', 'US'),
  ('00000000-0000-0000-0000-0000000000c1', 'EGP', 'EG', null),
  ('00000000-0000-0000-0000-0000000000d1', 'EGP', 'EG', null);
insert into public.zad_fcm_tokens (user_id, token) values
  ('00000000-0000-0000-0000-0000000000a1', 'a1'),
  ('00000000-0000-0000-0000-0000000000b1', 'b1'),
  ('00000000-0000-0000-0000-0000000000c1', 'c1');
-- d1 بدأ ربط تليجرام وماكمّلش.
insert into public.telegram_bindings (user_id) values ('00000000-0000-0000-0000-0000000000d1');
insert into public.family_groups (id) values ('00000000-0000-0000-0000-00000000f000');
insert into public.family_members (family_id, user_id, role) values
  ('00000000-0000-0000-0000-00000000f000', '00000000-0000-0000-0000-0000000000c1', 'child');

select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz - interval '1 hour') = 0, '2 am is not a check hour');
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz) = 1, '3 am is checked; traveller, child and unreachable are not');
select pg_temp.check(exists (select 1 from public.zad_voice_moments
  where user_id = '00000000-0000-0000-0000-0000000000a1' and dedupe_key = 'rain_soon:2026-11-15:3'
    and (facts ->> 'local_hour')::int = 3), 'keyed by the night hour');
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz) = 0, 'the same hour twice adds nothing');
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz + interval '12 hours') = 1, '3 pm is checked');

update public.zad_voice_moments set status = 'sent' where dedupe_key = 'rain_soon:2026-11-15:3';
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz + interval '15 hours') = 0, 'warned once today: no more checks');
update public.telegram_bindings set chat_id = 1, bound_at = now();
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz + interval '24 hours') = 2, 'a new day is checked again, a bound Telegram chat counts');

update public.zad_voice_moments set status = 'skipped' where status = 'pending';
update public.zad_voice_moments set created_at = :night::timestamptz;
select public.zad_enqueue_rain_soon(:night::timestamptz + interval '49 hours');
select pg_temp.check(not exists (select 1 from public.zad_voice_moments where status = 'skipped'), 'old skipped rain rows are gone');
select pg_temp.check(exists (select 1 from public.zad_voice_moments where status = 'sent'), 'a sent row stays');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_enqueue_rain_soon(timestamptz)', 'execute'), 'not callable by users');
