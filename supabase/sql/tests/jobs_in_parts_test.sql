-- 20261233900000_jobs_in_parts_and_alarm.
\set ON_ERROR_STOP on
do $$
declare
  j record;
  v jsonb;
begin
  -- Each job covers the ten parts once, and what it sends names its part.
  for j in select * from cron.job where jobname in ('nightly-dream-reflection', 'brain-daily-analysis') loop
    assert (select array_agg(m % 10 order by m % 10) from generate_series(
              split_part(split_part(j.schedule, ' ', 1), '-', 1)::int,
              split_part(split_part(j.schedule, ' ', 1), '-', 2)::int) m) = array[0,1,2,3,4,5,6,7,8,9], j.schedule;
    execute j.command;
  end loop;
  assert (select count(*) from net.sent where (body->>'part')::int = extract(minute from now())::int % 10) = 2, 'part';
  assert (select array_agg(body->>'action' order by body->>'action') from net.sent)
         = array['nightly_dream_reflection', 'run_daily_brain'], 'actions';

  -- Pruning: a frequent job keeps a day of successes and all recent failures, a daily one keeps 14 days.
  insert into cron.job (jobid, jobname, schedule) values (101, 'often', '*/5 * * * *'), (102, 'rare', '5 4 * * *');
  insert into cron.job_run_details (jobid, status, end_time) values
    (101, 'succeeded', now() - interval '2 hours'), (101, 'succeeded', now() - interval '2 days'),
    (101, 'failed', now() - interval '2 days'), (102, 'succeeded', now() - interval '2 days'),
    (102, 'failed', now() - interval '20 days');
  assert public.zad_prune_cron_history() = 2, 'prunes the old success and the 20-day-old row';
  assert (select count(*) from cron.job_run_details) = 3, 'keeps the rest';

  -- What the calls answered.
  assert public.zad_diag_http_calls() = '{"total":0,"failed":0,"sample":null}'::jsonb, 'empty';
  insert into net._http_response values (200, 'ok', false, null, now()), (500, 'read_failed', false, null, now()),
    (null, null, true, 'Timeout', now()), (500, 'read_failed', false, null, now()), (500, 'old', false, null, now() - interval '7 hours');
  v := public.zad_diag_http_calls();
  assert v = '{"total":4,"failed":3,"sample":"500 read_failed"}'::jsonb, v::text;
  assert not has_function_privilege('authenticated', 'public.zad_diag_http_calls()', 'execute'), 'server only';
end $$;
