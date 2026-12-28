\set ON_ERROR_STOP on
do $$ begin
  assert not exists (select jobname, schedule, command from cron.job where jobname in (select jobname from public.jobs_before)
                     except select * from public.jobs_before), 'the undo gives back the same jobs';
end $$;
