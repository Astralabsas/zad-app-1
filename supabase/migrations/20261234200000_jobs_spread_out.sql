-- Background jobs spread over the hour, and the free server's memory (29/12/2026).
--
-- The server has 406 MB and swapped about 450 MB on a quiet night. Two causes that no customer sees:
-- 1. Many jobs start in the same minute, and three call a function every minute without asking whether there is work.
--    They were cut into 20 and 30 parts for 1,000 homes; there are about 50. Fewer parts, same rhythm: every home is
--    still handled twice an hour (wake), every 20 minutes (check-ins) and once an hour (evening digest).
-- 2. cron.job_run_details holds 26,000 rows in 105 MB, and the health report reads it four times an hour.
--
-- The minutes come from a search for the lowest busiest minute (weight 3 for a job that always calls a function, 1 for
-- the rest): the busiest evening minute goes from 20 to 11, the hour from 802 to 532.
-- Not moved, because a person waits for that minute: reminders, glucose, voice backlog, reactions, agent tasks,
-- handoffs, missed doses.
--
-- shortcut: about 4 homes in each part, go back to more parts when a part nears its 55 seconds (some 1,000 homes).
--
-- Rollback: supabase/sql/rollback/20261234200000_jobs_spread_out.sql

do $$
declare
  j record;
  v_job record;
  v_new text;
begin
  if to_regnamespace('cron') is null then return; end if;

  for j in select * from (values
    ('home-state-refresh', '1-59/2 * * * *'), ('voice-moments-processor', '3-59/5 * * * *'),
    ('energy-settle-5min', '2-59/5 * * * *'), ('support-handoff-idle', '9-59/10 * * * *'),
    ('ops-alert-15min', '1-59/15 * * * *'), ('zad-away-cover-return', '29 * * * *'),
    ('family-polls-close-due', '33 * * * *'), ('brain-health-watchdog', '45 * * * *'),
    ('habit-trials', '37 * * * *'), ('zad-council-tick', '49 * * * *'), ('pet-calls-hourly', '33 * * * *'),
    ('founder-watch', '25 * * * *'), ('ignored-days-hourly', '53 * * * *'), ('memory-checks', '49 * * * *'),
    ('agent-proactive-scan-hourly', '41 * * * *'), ('monthly-story', '37 * * * *'),
    ('zad-moments-housekeeping', '29 * * * *'), ('rain-soon-hourly', '57 * * * *')) v(name, sched)
  loop
    perform cron.alter_job(job_id := c.jobid, schedule := j.sched) from cron.job c where c.jobname = j.name;
  end loop;

  for j in select * from (values
    ('wake-suggestions', '*/2 * * * *', '(extract(minute from now())::int % 30) / 2', 15),
    ('telegram-checkin-daily', '3-59/4 15-21 * * *', '((extract(minute from now())::int - 3) % 20) / 4', 5),
    ('attention-evening-digest', '5-21/4 * * * *', '(extract(minute from now())::int - 5) / 4', 5)) v(name, sched, part, parts)
  loop
    select * into v_job from cron.job c where c.jobname = j.name;
    continue when not found;
    v_new := regexp_replace(v_job.command, '''part'',[^,]*,\s*''parts'',\s*\d+', format('''part'', %s, ''parts'', %s', j.part, j.parts));
    if strpos(v_new, format('''part'', %s, ''parts'', %s', j.part, j.parts)) = 0 then
      raise exception '% does not name its part', j.name; -- a new rhythm with the old parts would skip homes
    end if;
    perform cron.alter_job(job_id := v_job.jobid, schedule := j.sched, command := v_new);
  end loop;
end $$;

-- As in 20261233900000, and «1-59/2» is a frequent job too.
create or replace function public.zad_prune_cron_history(p_keep interval default interval '14 days')
returns integer
language plpgsql
security definer
set search_path to 'public', 'cron'
as $function$
declare
  v_n integer;
begin
  delete from cron.job_run_details d
   where d.end_time < now() - p_keep
      or (d.status = 'succeeded'
          and d.end_time < now() - interval '1 day'
          and d.jobid in (select j.jobid from cron.job j where j.schedule ~ '^[^ ]*[*/-][^ ]* \* \* \* \*$'));
  get diagnostics v_n = row_count;
  return v_n;
end;
$function$;

-- The same rows in a table without the holes. A busy table is left as it is: the jobs matter more than the space.
do $$
begin
  if to_regclass('cron.job_run_details') is null then return; end if;
  perform set_config('lock_timeout', '10s', true);
  perform public.zad_prune_cron_history();
  lock table cron.job_run_details in access exclusive mode;
  create temp table job_runs_kept on commit drop as select * from cron.job_run_details;
  truncate cron.job_run_details;
  insert into cron.job_run_details select * from job_runs_kept;
exception when lock_not_available then
  raise notice 'job_run_details is busy, not compacted';
end $$;
