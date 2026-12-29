-- Undoes 20261234200000: the minutes and the parts as they were. The wider prune rule and the compact log may stay.
do $$
declare
  j record;
begin
  for j in select * from (values
    ('home-state-refresh', '*/2 * * * *'), ('voice-moments-processor', '*/5 * * * *'), ('energy-settle-5min', '*/5 * * * *'),
    ('support-handoff-idle', '*/10 * * * *'), ('ops-alert-15min', '*/15 * * * *'), ('zad-away-cover-return', '23 * * * *'),
    ('family-polls-close-due', '23 * * * *'), ('brain-health-watchdog', '23 * * * *'), ('habit-trials', '23 * * * *'),
    ('zad-council-tick', '37 * * * *'), ('pet-calls-hourly', '37 * * * *'), ('founder-watch', '37 * * * *'),
    ('ignored-days-hourly', '13 * * * *'), ('memory-checks', '11 * * * *'), ('agent-proactive-scan-hourly', '7 * * * *'),
    ('monthly-story', '3 * * * *'), ('zad-moments-housekeeping', '17 * * * *'), ('rain-soon-hourly', '17 * * * *')) v(name, sched)
  loop
    perform cron.alter_job(job_id := c.jobid, schedule := j.sched) from cron.job c where c.jobname = j.name;
  end loop;
  for j in select * from (values
    ('wake-suggestions', '* * * * *', 'extract(minute from now())::int % 30', 30),
    ('telegram-checkin-daily', '* 15-21 * * *', 'extract(minute from now())::int % 20', 20),
    ('attention-evening-digest', '5-24 * * * *', 'extract(minute from now())::int - 5', 20)) v(name, sched, part, parts)
  loop
    perform cron.alter_job(job_id := c.jobid, schedule := j.sched, command := regexp_replace(c.command,
      '''part'',[^,]*,\s*''parts'',\s*\d+', format('''part'', %s, ''parts'', %s', j.part, j.parts)))
      from cron.job c where c.jobname = j.name and c.command ~ '''part'','; -- a job without parts was never changed
  end loop;
end $$;
