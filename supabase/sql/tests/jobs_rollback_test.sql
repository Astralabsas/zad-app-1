-- supabase/sql/rollback/20261233900000_jobs_whole_again.sql, run after the migration it undoes.
\set ON_ERROR_STOP on
do $$
declare j record;
begin
  assert (select array_agg(schedule order by jobname) from cron.job
           where jobname in ('nightly-dream-reflection', 'brain-daily-analysis')) = array['53 4 * * *', '17 3 * * *'], 'one run a day';
  for j in select * from cron.job where jobname in ('nightly-dream-reflection', 'brain-daily-analysis') loop execute j.command; end loop;
  assert (select count(*) from net.sent) = 2 and not exists (select 1 from net.sent where body ? 'part'), 'no part';
  assert (select array_agg(body->>'action' order by body->>'action') from net.sent)
         = array['nightly_dream_reflection', 'run_daily_brain'], 'actions';
end $$;
