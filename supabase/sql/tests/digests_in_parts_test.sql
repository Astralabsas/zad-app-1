-- 20261234080000_digests_in_parts, after jobs_in_parts_scaffold.sql and the migration twice.
\set ON_ERROR_STOP on
do $$
declare
  j record;
  c text;
begin
  assert (select count(*) from cron.job where jobname in ('telegram-checkin-daily', 'telegram-subscription-alerts-daily',
    'attention-evening-digest', 'family-morning-digest', 'parent-digest-weekly')) = 5, 'the five jobs, once each';
  for j in select * from (values
    ('telegram-checkin-daily', '* 15-21 * * *', '20'), ('telegram-subscription-alerts-daily', '0-19 9 * * *', '20'),
    ('attention-evening-digest', '5-24 * * * *', '20'), ('family-morning-digest', '10-29 5 * * *', '20'),
    ('parent-digest-weekly', '0-19 9 * * 5', '20')) v(name, sched, parts)
  loop
    select command into c from cron.job where jobname = j.name and schedule = j.sched;
    assert c like '%''parts'', ' || j.parts || '%', j.name;
    assert c like '%zad_cron_secret(%', j.name || ' reads its secret from the vault';
  end loop;

  -- Before the new code has run once, a gated job calls only on its first minute; after, on every minute.
  select command into c from cron.job where jobname = 'telegram-subscription-alerts-daily';
  delete from net.sent;
  execute c;
  assert (select count(*) from net.sent) = case when extract(minute from now())::int = 0 then 1 else 0 end, 'gated';
  insert into public.zad_job_sends (job, ref, day) values ('ready', 'subscription_alerts', '1970-01-01')
    on conflict (job, user_id, ref, day) do nothing;
  insert into public.zad_job_sends (job, ref, day) values ('ready', 'subscription_alerts', '1970-01-01')
    on conflict (job, user_id, ref, day) do nothing;
  assert (select count(*) from public.zad_job_sends) = 1, 'a claim is taken once, also without a user';
  delete from net.sent;
  execute c;
  assert (select count(*) from net.sent where (body->>'parts')::int = 20) = 1, 'runs once the code is ready';
  assert not has_table_privilege('authenticated', 'public.zad_job_sends', 'select'), 'server only';
end $$;
