-- zad_chef_trend_items (20261130090000): today only, k>=5, signed-in customers only, no writes.
--   psql < scratch_scaffold.sql ; psql < ...trend_surge_record.sql ; psql < ...chef_trend_items.sql ; psql < this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
begin;
do $$ declare n int; r record; d text := to_char((now() at time zone 'utc')::date, 'YYYY-MM-DD'); begin
  perform public.zad_trend_surge_record(d::date, '[{"item":"لبن","houses":8,"count":20,"baseline":2,"z":12.7},{"item":"رز","houses":6,"count":30,"baseline":2,"z":19}]');
  perform public.zad_trend_surge_record(((now() at time zone 'utc')::date - 1), '[{"item":"عيش","houses":9,"count":30,"baseline":2,"z":19}]');
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000001","role":"authenticated"}', true);
  select count(*) into n from public.zad_chef_trend_items();
  assert n = 2, 'today only, got ' || n;
  select * into r from public.zad_chef_trend_items(10) limit 1;
  assert r.item_key = 'رز', 'highest z first, got ' || r.item_key;
  assert (select count(*) from public.zad_chef_trend_items(1)) = 1, 'limit ignored';
  perform set_config('request.jwt.claims', '{}', true);
  assert (select count(*) from public.zad_chef_trend_items()) = 0, 'anonymous read';
  assert has_function_privilege('authenticated', 'public.zad_chef_trend_items(integer)', 'execute'), 'customers cannot read';
  assert not has_function_privilege('anon', 'public.zad_chef_trend_items(integer)', 'execute');
end $$;
rollback;
\echo chef_trend_items_test: all checks passed
