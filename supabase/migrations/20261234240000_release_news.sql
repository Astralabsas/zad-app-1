-- Hourly check (daytime UTC) that sends release news once when RELEASE.version appears on Google Play.
-- Uses the same header and Vault secret as flyer_health (20261123050000_flyer_health_alert.sql).
--
-- Rollback: supabase/sql/rollback/20261234240000_release_news.sql

do $$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobname) from cron.job where jobname = 'release-news-hourly';

    perform cron.schedule(
      'release-news-hourly',
      '20 9-18 * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=release_news',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'X-Realtime-Push-Secret', public.zad_cron_secret('zad_realtime_push_secret')
          ),
          body := '{}'::jsonb,
          timeout_milliseconds := 55000
        ) as request_id;
      $cron$
    );
  end if;
end
$$;
