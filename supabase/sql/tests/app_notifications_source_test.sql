-- app_notifications.source, on a scratch database:
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20261231720000_app_notifications_source.sql
--   psql < supabase/sql/tests/app_notifications_source_test.sql
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$
declare u uuid := gen_random_uuid();
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public'
      and table_name = 'app_notifications' and column_name = 'source' and data_type = 'text' and is_nullable = 'YES') then
    raise exception 'FAIL: app_notifications.source text null missing';
  end if;
  insert into public.app_notifications (user_id, title, message) values (u, 't', 'm');
  insert into public.app_notifications (user_id, title, message, source) values (u, 't2', 'm2', 'budget');
  if (select count(*) from public.app_notifications where user_id = u and source is null) <> 1 then
    raise exception 'FAIL: old writers must leave source null';
  end if;
  if (select source from public.app_notifications where user_id = u and title = 't2') <> 'budget' then
    raise exception 'FAIL: source not stored';
  end if;
  raise notice 'app_notifications_source: all checks passed';
end $$;
