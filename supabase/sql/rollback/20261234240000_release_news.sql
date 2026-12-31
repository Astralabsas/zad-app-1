-- Undo of 20261234240000_release_news.sql: remove the automatic release-news cron job.
do $$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobname) from cron.job where jobname = 'release-news-hourly';
  end if;
end
$$;
