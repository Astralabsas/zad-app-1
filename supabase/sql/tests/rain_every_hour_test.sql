-- المطر كل ساعة (migration 20261202180000), on a scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/rain_soon_scaffold.sql
--   psql < supabase/migrations/20261115010000_rain_soon.sql
--   psql < supabase/migrations/20261202180000_rain_every_hour.sql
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

-- ٠٠:١٥ UTC = ٢:١٥ الفجر في القاهرة.
\set night '''2026-11-15 00:15:00+00'''

insert into auth.users (id, last_sign_in_at) values
  ('00000000-0000-0000-0000-0000000000a1', :night::timestamptz - interval '1 day'),  -- نشط
  ('00000000-0000-0000-0000-0000000000b1', :night::timestamptz - interval '1 day'),  -- مسافر
  ('00000000-0000-0000-0000-0000000000c1', :night::timestamptz - interval '1 day');  -- طفل
insert into public.zad_users (id, currency, country, travel_country) values
  ('00000000-0000-0000-0000-0000000000a1', 'EGP', 'EG', null),
  ('00000000-0000-0000-0000-0000000000b1', 'EGP', 'EG', 'US'),
  ('00000000-0000-0000-0000-0000000000c1', 'EGP', 'EG', null);
insert into public.family_groups (id) values ('00000000-0000-0000-0000-00000000f000');
insert into public.family_members (family_id, user_id, role) values
  ('00000000-0000-0000-0000-00000000f000', '00000000-0000-0000-0000-0000000000c1', 'child');

select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz) = 1, '2 am is checked; traveller and child are not');
select pg_temp.check(exists (select 1 from public.zad_voice_moments
  where user_id = '00000000-0000-0000-0000-0000000000a1' and dedupe_key = 'rain_soon:2026-11-15:2'
    and (facts ->> 'local_hour')::int = 2), 'keyed by the night hour');
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz) = 0, 'the same hour twice adds nothing');
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz + interval '11 hours') = 1, '1 pm, between the old checks, is checked');

update public.zad_voice_moments set status = 'sent' where dedupe_key = 'rain_soon:2026-11-15:2';
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz + interval '12 hours') = 0, 'warned once today: no more checks');
select pg_temp.check(public.zad_enqueue_rain_soon(:night::timestamptz + interval '24 hours') = 1, 'a new day is checked again');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_enqueue_rain_soon(timestamptz)', 'execute'), 'not callable by users');
