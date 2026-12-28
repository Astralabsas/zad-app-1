-- The five offer jobs as 20261104234500, 20261107171700 and 20261114031700 left them (the call shortened).
create function public.zad_deal_season_on() returns boolean language sql as $$ select current_setting('test.season', true) = 'on' $$;
insert into cron.job (jobname, schedule, command)
select n, s, format($c$select net.http_post(url := 'u', headers := '{}', body := '{"action":"%s"}'::jsonb, timeout_milliseconds := 1) as request_id
    where (extract(isodow from now()) = 4 or public.zad_deal_season_on())
      and true;$c$, n)
  from (values ('deals-search-weekly', '41,51 3 * * *'), ('deals-search-weekly-more', '1,11,21,31,41,51 4,5 * * *'),
               ('deals-youtube-weekly', '17,27,37,47,57 6,7 * * *'), ('deals-tiktok-daily', '23,43 10,11,12 * * *')) v(n, s);
insert into cron.job (jobname, schedule, command) values ('trends-week', '17 9 * * 1,4', 'select 1');
create table public.jobs_before as select jobname, schedule, command from cron.job;
