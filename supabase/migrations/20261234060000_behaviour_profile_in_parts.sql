-- The nightly behaviour profile ran every account in one request, which outgrows the time and CPU limit of one run.
-- Now 12 runs, five minutes apart, each takes its share (part of parts, by account id). It moves from 23:00 to 22:00
-- so that the last part still ends before forecasts-daily (23:17) reads the new averages.
--
-- Rollback: re-run 20260929220000_update_behavior_profile_cron_secret.sql (one run at 23:00, every account).

select cron.schedule(
  'update-behavior-profile-daily',
  '*/5 22 * * *',
  $job$
  select net.http_post(
      url:='https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/update-behavior-profile',
      headers:=jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body:=jsonb_build_object('part', extract(minute from now())::int / 5, 'parts', 12),
      timeout_milliseconds:=60000
    ) as request_id;
  $job$
);
