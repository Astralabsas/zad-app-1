-- The wake and awareness tick in small runs.
-- Two jobs sent the same body, `wake-suggestions` (20261232200000, minute 10) and `wake-and-aware-hourly`
-- (20261233020000, minute 35), so every account was handled twice an hour, all of them in one request each time.
-- Now one job runs every minute and takes a thirtieth of the homes: every account is still handled twice an hour.
-- A function that does not read `part` yet handles everyone on each call; its own "already sent" guards still apply.
-- Rollback: reschedule `wake-suggestions` as in 20261232200000 and `wake-and-aware-hourly` as in 20261233020000.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule('wake-and-aware-hourly')
    where exists (select 1 from cron.job where jobname = 'wake-and-aware-hourly');
    perform cron.unschedule('wake-suggestions')
    where exists (select 1 from cron.job where jobname = 'wake-suggestions');

    perform cron.schedule(
      'wake-suggestions',
      '* * * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
          ),
          body := jsonb_build_object(
            'action', 'run_wake_suggestions',
            'part', extract(minute from now())::int % 30,
            'parts', 30
          ),
          timeout_milliseconds := 55000
        ) as request_id;
      $cron$
    );
  end if;
end
$$;
