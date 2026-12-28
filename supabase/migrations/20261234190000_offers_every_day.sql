-- Offers looked the same all week: outside a season, search, YouTube and TikTok ran on Thursday only, and trends on
-- Monday and Thursday. The week's runs are now spread over its days. A store still waits its 6 days
-- (zad_deal_refresh_interval), so the number of paid searches a week stays about the same:
--   deals-search-weekly       2 runs every day       (with -more, Thursday alone had 14)
--   deals-search-weekly-more  in a season only
--   deals-youtube-weekly      2 runs every day       (was 10 on Thursday)
--   deals-tiktok-daily        1 run every day        (was 6 on Thursday)
--   trends-week               every day; zad-brain skips a country that has trends from the last 3 days
-- In a season every run works, as before.
--
-- Rollback: supabase/sql/rollback/20261234190000_offers_every_day.sql

do $$
declare
  j record;
  v_thursday constant text := 'extract(isodow from now()) = 4';
begin
  if to_regnamespace('cron') is null then return; end if;
  for j in
    select c.jobname, c.schedule, c.command, w.outside
      from cron.job c
      join (values
        ('deals-search-weekly', 'true'),
        ('deals-search-weekly-more', 'false'),
        ('deals-youtube-weekly', 'to_char(now() at time zone ''UTC'', ''HH24MI'') < ''0630'''),
        ('deals-tiktok-daily', 'to_char(now() at time zone ''UTC'', ''HH24MI'') < ''1030''')
      ) as w(jobname, outside) on w.jobname = c.jobname
     where position(v_thursday in c.command) > 0
  loop
    perform cron.unschedule(j.jobname);
    perform cron.schedule(j.jobname, j.schedule, replace(j.command, v_thursday, j.outside));
  end loop;

  for j in select c.jobname, c.command from cron.job c where c.jobname = 'trends-week' loop
    perform cron.unschedule(j.jobname);
    perform cron.schedule(j.jobname, '17 9 * * *', j.command);
  end loop;
end $$;
