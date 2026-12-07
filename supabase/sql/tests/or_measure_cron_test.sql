-- 20261231850000_or_measure_weekly_cron. Scratch only:
--   psql < scratch_scaffold.sql ; psql < 20261231850000_or_measure_weekly_cron.sql ; psql < this
-- The migration must apply on a scratch DB without pg_cron / zad_cron_secret; if pg_cron exists the job must be weekly and never open a flag.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$
declare c text;
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    execute $q$select command from cron.job where jobname = 'zad-or-measure-weekly'$q$ into c;
    if c is not null then
      assert c like '%"action":"or_measure"%', 'wrong action';
      assert c like '%zad_proactive_cron_secret%', 'wrong secret';
    end if;
  end if;
end $$;
