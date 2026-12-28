-- Undo of 20261234190000_offers_every_day.sql: Thursday only outside a season, trends on Monday and Thursday.
do $$
declare
  j record;
begin
  for j in
    select c.jobname, c.schedule, c.command, w.outside
      from cron.job c
      join (values
        ('deals-search-weekly', '(true or '),
        ('deals-search-weekly-more', '(false or '),
        ('deals-youtube-weekly', '(to_char(now() at time zone ''UTC'', ''HH24MI'') < ''0630'' or '),
        ('deals-tiktok-daily', '(to_char(now() at time zone ''UTC'', ''HH24MI'') < ''1030'' or ')
      ) as w(jobname, outside) on w.jobname = c.jobname
  loop
    perform cron.unschedule(j.jobname);
    perform cron.schedule(j.jobname, j.schedule, replace(j.command, j.outside, '(extract(isodow from now()) = 4 or '));
  end loop;
  for j in select c.jobname, c.command from cron.job c where c.jobname = 'trends-week' loop
    perform cron.unschedule(j.jobname);
    perform cron.schedule(j.jobname, '17 9 * * 1,4', j.command);
  end loop;
end $$;
