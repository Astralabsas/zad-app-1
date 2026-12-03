-- 2027 Eid dates (migration 20261204190000), on a scratch database:
--
--   psql < supabase/sql/tests/eid_2027_scaffold.sql
--   psql < supabase/migrations/20261204190000_eid_2027_dates.sql
--   psql < supabase/sql/tests/eid_2027_dates_test.sql
--
-- Run from the repository root (the re-run check reads the migration).

\set ON_ERROR_STOP on

create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;

create or replace function pg_temp.win(n int, a date, b date) returns boolean language sql as $$
  select exists (select 1 from public.seasonal_event_windows
    where event_id = ('00000000-0000-0000-0000-00000000000' || n)::uuid and year = 2027
      and start_date::date = a and end_date::date = b) $$;

select pg_temp.check(pg_temp.win(1, '2027-02-08', '2027-03-08'), 'Ramadan ends the day before the Eid');
select pg_temp.check(pg_temp.win(2, '2027-03-09', '2027-03-11'), 'Eid al-Fitr on 9 March');
select pg_temp.check(pg_temp.win(3, '2027-05-16', '2027-05-19'), 'Eid al-Adha on 16 May');
select pg_temp.check(pg_temp.win(4, '2027-08-15', '2027-09-05'), 'school untouched');

-- A re-run changes nothing, and a later manual correction survives it.
update public.seasonal_event_windows set start_date = '2027-05-17', end_date = '2027-05-21'
 where event_id = '00000000-0000-0000-0000-000000000002' and year = 2027;
\i supabase/migrations/20261204190000_eid_2027_dates.sql
select pg_temp.check(pg_temp.win(2, '2027-05-17', '2027-05-21'), 're-applying keeps a manual edit');
select pg_temp.check(pg_temp.win(3, '2027-05-16', '2027-05-19'), 'idempotent');
