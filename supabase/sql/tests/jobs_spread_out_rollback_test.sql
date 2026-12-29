do $$ begin
  assert not exists (select 1 from cron.job c join public.jobs_before b using (jobname)
    where (c.schedule, regexp_replace(c.command, '\s+', ' ', 'g')) is distinct from (b.schedule, b.command)), 'every job as it was';
end $$;
