-- 7.6 measurement log, on a scratch database:
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20261231700000_forecast_measurements.sql
--   psql < supabase/sql/tests/forecast_measurements_test.sql
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  if not (select relrowsecurity from pg_class where oid = 'public.zad_forecast_measurements'::regclass) then
    raise exception 'FAIL: RLS off on zad_forecast_measurements';
  end if;
  if exists (select 1 from pg_policies where tablename = 'zad_forecast_measurements') then
    raise exception 'FAIL: zad_forecast_measurements must have no policies';
  end if;
  insert into public.zad_forecast_measurements (kind, n, households, passed, reason) values ('twin_forecast', 3, 1, false, 'n<40');
  if (select count(*) from public.zad_forecast_measurements where kind = 'twin_forecast' and not passed) <> 1 then
    raise exception 'FAIL: insert/read';
  end if;
  raise notice 'ok: forecast_measurements';
end $$;
