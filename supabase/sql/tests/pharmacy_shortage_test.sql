-- zad_pharmacy_shortage_candidates (20261130140000): short medicines per owner, fresh rounded location, server only. Scratch only:
--   psql < scratch_scaffold.sql; psql < pharmacy_shortage_scaffold.sql; psql < the migration; psql < this file
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
begin;
do $$ declare r record; n int; a_priv uuid; a_ok uuid;
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); c uuid := gen_random_uuid();
begin
  insert into zad_users (id, country, last_lat, last_lon, last_location_at) values
    (a, 'EG', 30.04567, 31.23891, now()),
    (b, 'EG', 30.0, 31.0, now() - interval '30 days'),   -- stale location, still returned without it
    (c, 'EG', 30.0, 31.0, now());                         -- stock is plentiful
  insert into zad_pharmacy_items (user_id, name, remaining_quantity, daily_dose_count, units_per_dose, is_private) values
    (a, 'بنادول', 4, 2, 1, false),      -- 2 days: short
    (a, 'انسولين', 3, 1, 1, true),      -- private, short: stays with its owner row only
    (a, 'فيتامين', 90, 1, 1, false),    -- plenty
    (a, 'مسكن', 1, 0, 1, false),        -- no schedule: excluded
    (b, 'اوميبرازول', 2, 1, 1, false),
    (c, 'كالسيوم', 60, 1, 1, false);

  select * into r from zad_pharmacy_shortage_candidates() where user_id = a;
  assert jsonb_array_length(r.items) = 2, 'only short scheduled medicines, got ' || r.items::text;
  assert r.lat = 30.046 and r.lon = 31.239, 'location rounded to 3 decimals, got ' || r.lat || ',' || r.lon;
  assert r.sent_today = 0 and r.tz = 'Africa/Cairo';
  assert not (r.items::text like '%for_person%' or r.items::text like '%family_member%'), 'no person leak';

  select * into r from zad_pharmacy_shortage_candidates() where user_id = b;
  assert r.lat is null and r.lon is null, 'stale location is dropped';
  select count(*) into n from zad_pharmacy_shortage_candidates() where user_id = c;
  assert n = 0, 'household with plenty is excluded';
  select count(*) into n from zad_pharmacy_shortage_candidates() x where x.user_id not in (a, b, c);
  assert n = 0, 'no foreign owners';

  select id into a_ok from zad_pharmacy_items where user_id = a and name = 'بنادول';
  select id into a_priv from zad_pharmacy_items where user_id = a and name = 'انسولين';
  insert into app_notifications (user_id, title, message, dedupe_key)
    values (a, 't', 'm', 'pharmacy_short:' || a_ok || ':2026-11-29');
  select * into r from zad_pharmacy_shortage_candidates() where user_id = a;
  assert jsonb_array_length(r.items) = 1 and (r.items -> 0 ->> 'id')::uuid = a_priv, 'recently alerted item is skipped for 3 days';
  assert r.sent_today = 1, 'daily counter, got ' || r.sent_today;

  assert not has_function_privilege('authenticated', 'public.zad_pharmacy_shortage_candidates(integer)', 'execute'), 'customers can call';
  assert not has_function_privilege('anon', 'public.zad_pharmacy_shortage_candidates(integer)', 'execute');
  assert has_function_privilege('service_role', 'public.zad_pharmacy_shortage_candidates(integer)', 'execute');
end $$;
rollback;
\echo pharmacy_shortage_test: all checks passed
