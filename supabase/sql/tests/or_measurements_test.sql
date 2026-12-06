-- سجل قياس البند ١١ (20261231800000_or_measurements): RLS شغال، والعميل مالوش قراية ولا كتابة، والـkind محصور.
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/migrations/20261231800000_or_measurements.sql
--   psql < supabase/sql/tests/or_measurements_test.sql

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;


do $$
declare ok boolean;
begin
  if not (select relrowsecurity from pg_class where oid = 'public.zad_or_measurements'::regclass) then
    raise exception 'FAIL: RLS is off on zad_or_measurements';
  end if;
  if has_table_privilege('anon', 'public.zad_or_measurements', 'select')
     or has_table_privilege('authenticated', 'public.zad_or_measurements', 'select')
     or has_table_privilege('authenticated', 'public.zad_or_measurements', 'insert') then
    raise exception 'FAIL: client roles hold a grant on zad_or_measurements';
  end if;

  insert into public.zad_or_measurements (kind, n, households, passed, reason) values ('layered_solve', 0, 0, false, 'not_enough_cases');
  begin
    insert into public.zad_or_measurements (kind, n, households, reason) values ('other', 0, 0, 'x');
    raise exception 'FAIL: unknown kind accepted';
  exception when check_violation then null;
  end;
  if (select passed from public.zad_or_measurements limit 1) then raise exception 'FAIL: passed must default to false'; end if;
  raise notice 'or_measurements: ok';
end $$;
