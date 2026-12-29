-- After jobs_in_parts_scaffold.sql: pg_cron's alter_job, and the jobs as 28/12 left them (the calls shortened).
create function cron.alter_job(job_id bigint, schedule text default null, command text default null) returns void language sql as
  $$ update cron.job j set schedule = coalesce($2, j.schedule), command = coalesce($3, j.command) where j.jobid = $1 $$;
insert into cron.job (jobname, schedule, command)
select n, s, format($c$select net.http_post(url := 'u', headers := '{}', body := jsonb_build_object('action', 'a',
    'part', %s,
    'parts', %s), timeout_milliseconds := 1)$c$, p, k)
  from (values ('wake-suggestions', '* * * * *', 'extract(minute from now())::int % 30', 30),
               ('telegram-checkin-daily', '* 15-21 * * *', 'extract(minute from now())::int % 20', 20),
               ('attention-evening-digest', '5-24 * * * *', 'extract(minute from now())::int - 5', 20)) v(n, s, p, k);
insert into cron.job (jobname, schedule, command) values
  ('home-state-refresh', '*/2 * * * *', 'h'), ('voice-moments-processor', '*/5 * * * *', 'v'), ('energy-settle-5min', '*/5 * * * *', 'e'),
  ('support-handoff-idle', '*/10 * * * *', 's'), ('ops-alert-15min', '*/15 * * * *', 'o'), ('zad-away-cover-return', '23 * * * *', 'a'),
  ('family-polls-close-due', '23 * * * *', 'f'), ('brain-health-watchdog', '23 * * * *', 'b'), ('habit-trials', '23 * * * *', 't'),
  ('zad-council-tick', '37 * * * *', 'c'), ('pet-calls-hourly', '37 * * * *', 'p'), ('founder-watch', '37 * * * *', 'w'),
  ('ignored-days-hourly', '13 * * * *', 'i'), ('memory-checks', '11 * * * *', 'm'), ('agent-proactive-scan-hourly', '7 * * * *', 'r'),
  ('monthly-story', '3 * * * *', 'y'), ('zad-moments-housekeeping', '17 * * * *', 'k'), ('rain-soon-hourly', '17 * * * *', 'n'),
  ('reminders-minutely', '* * * * *', 'dose'), ('glucose-alerts-minutely', '* * * * *', 'sugar'), ('agent-tasks-processor', '*/5 * * * *', 'task'),
  ('agent-handoffs-5min', '*/5 * * * *', 'hand'), ('record-missed-doses-hourly', '5 * * * *', 'missed');
create table public.jobs_before as select jobname, schedule, regexp_replace(command, '\s+', ' ', 'g') as command from cron.job;
insert into cron.job_run_details (jobid, status, end_time)
select jobid, s, now() - a from cron.job, (values ('succeeded', interval '2 days'), ('failed', interval '2 days'), ('succeeded', interval '1 hour')) v(s, a)
 where jobname in ('home-state-refresh', 'monthly-story');
