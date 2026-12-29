-- 20261234200000_jobs_spread_out, after the migration twice.
do $$
declare
  j record;
  m int;
  p int;
  seen int[];
begin
  -- Medicine, sugar and what a person timed keep their minute.
  assert not exists (select 1 from cron.job c join public.jobs_before b using (jobname)
    where c.jobname in ('reminders-minutely', 'glucose-alerts-minutely', 'agent-tasks-processor', 'agent-handoffs-5min',
      'record-missed-doses-hourly') and (c.schedule, c.command) is distinct from (b.schedule, b.command)), 'timed jobs did not move';

  -- In one round every part runs exactly once: no home is skipped and none is handled twice.
  for j in select c.*, k.round, substring(c.command from '''part'',([^,]*),') as expr, substring(c.command from '''parts'', (\d+)')::int as parts
             from cron.job c join (values ('wake-suggestions', 30), ('telegram-checkin-daily', 20), ('attention-evening-digest', 60)) k(n, round)
               on k.n = c.jobname
  loop
    for r in 0 .. 60 / j.round - 1 loop
      seen := '{}';
      for m in select g from generate_series(
          case when j.schedule like '*/%' then 0 else split_part(j.schedule, '-', 1)::int end,
          case when j.schedule like '*/%' then 59 else split_part(split_part(j.schedule, '/', 1), '-', 2)::int end,
          split_part(split_part(j.schedule, ' ', 1), '/', 2)::int) g where g / j.round = r
      loop
        execute 'select ' || replace(j.expr, 'extract(minute from now())', m::text) into p;
        seen := seen || p;
      end loop;
      assert (select array_agg(x order by x) from unnest(seen) x) = (select array_agg(x) from generate_series(0, j.parts - 1) x),
        format('%s round %s: %s', j.jobname, r, seen);
    end loop;
    execute j.command;
  end loop;

  -- The log keeps its rows; an old success of a frequent job goes, also when its schedule is «1-59/2».
  assert (select count(*) from cron.job_run_details d join cron.job c using (jobid) where c.jobname = 'home-state-refresh') = 2, 'frequent';
  assert (select count(*) from cron.job_run_details d join cron.job c using (jobid) where c.jobname = 'monthly-story') = 3, 'hourly';
end $$;
