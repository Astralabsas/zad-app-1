-- 20261234030000_jobs_for_1000_homes.
\set ON_ERROR_STOP on
do $$
declare
  j record;
  v_ids uuid[];
begin
  assert (select count(*) from cron.job where jobname in ('nightly-dream-reflection', 'brain-daily-analysis')) = 2, 'both, once';
  assert (select schedule from cron.job where jobname = 'nightly-dream-reflection') = '* 3 * * *', 'night';
  assert (select schedule from cron.job where jobname = 'brain-daily-analysis') = '* 4 * * *', 'morning';
  for j in select * from cron.job where jobname in ('nightly-dream-reflection', 'brain-daily-analysis') loop
    execute j.command;
  end loop;
  assert (select count(*) from net.sent
           where (body->>'part')::int = extract(minute from now())::int and (body->>'parts')::int = 60) = 2, 'body';

  insert into zad_users (id) values ('ffffffff-0000-4000-8000-000000000000'), ('11111111-0000-4000-8000-000000000000'),
    ('88888888-0000-4000-8000-000000000000');
  select array_agg(u) into v_ids from public.zad_active_user_ids(7) u;
  assert v_ids = (select array_agg(id order by id) from zad_users), 'a stable order, so pages do not overlap';
end $$;
