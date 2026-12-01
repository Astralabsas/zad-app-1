-- Coptic Christmas, Egypt only (migration 20261201010000), on a scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20261004120000_app_campaigns.sql
--   psql < supabase/migrations/20261005100000_app_campaigns_event_name.sql
--   psql < supabase/migrations/20261005160000_app_campaigns_stories.sql
--   psql < supabase/migrations/20261006000500_app_campaigns_peak_and_autumn.sql
--   psql < supabase/migrations/20261103140000_app_campaigns_winter.sql
--   psql < supabase/migrations/20261129200000_app_campaigns_festive_decor.sql
--   psql < supabase/migrations/20261201010000_app_campaigns_coptic_christmas.sql
--   psql < supabase/sql/tests/app_campaigns_coptic_christmas_test.sql
--
-- Run from the repository root (the re-run check reads the migration).
-- Raises on the first failed check; each passing one prints "ok:".

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;

-- 1. One row, Egypt only.
select pg_temp.check((select count(*) from public.app_campaigns where event_key = 'coptic_christmas') = 1,
  'one Coptic Christmas campaign');
select pg_temp.check((select bool_and(target_country = 'EG' and dialect is null) from public.app_campaigns
  where event_key = 'coptic_christmas'), 'for Egypt only');
select pg_temp.check((select bool_and(from_md = '01-05' and to_md = '01-07' and peak_md = '01-07' and season_slug is null)
  from public.app_campaigns where event_key = 'coptic_christmas'), '5 to 7 January, peaking on the 7th');
select pg_temp.check((select bool_and(particles = 'snow' and decor = 'pines' and badge = '' and story_slides = '[]'::jsonb
  and is_active) from public.app_campaigns where event_key = 'coptic_christmas'),
  'snow and pines, no badge, no stories');
select pg_temp.check((select bool_and(c.priority > o.priority) from public.app_campaigns c, public.app_campaigns o
  where c.event_key = 'coptic_christmas' and o.event_key in ('festive_season', 'winter')),
  'it wins over the year-end and winter seasons on its days');

-- 2. A dashboard edit survives a re-run, and no second row appears.
update public.app_campaigns set banner_title = 'عنوان من اللوحة' where event_key = 'coptic_christmas';
\i supabase/migrations/20261201010000_app_campaigns_coptic_christmas.sql
select pg_temp.check((select count(*) from public.app_campaigns where event_key = 'coptic_christmas') = 1,
  'a re-run adds no second row');
select pg_temp.check((select banner_title from public.app_campaigns where event_key = 'coptic_christmas')
  = 'عنوان من اللوحة', 're-applying keeps a dashboard edit');
