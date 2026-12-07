-- البند ١١: كرون أسبوعي (الاثنين ٠٦:٥٠ UTC) لـ zad-brain action or_measure. بيسجّل حكم الفلاجين في zad_or_measurements.
-- مابيفتحش أي فلاج. لو الداتا ناقصة (not_enough_cases) الحكم بيتسجّل passed=false، وده مقبول.
-- نفس سر W9/twin_forecast_measure: هيدر ZAD-PROACTIVE-CRON-SECRET من vault zad_proactive_cron_secret.
-- مارنّش لو pg_cron أو zad_cron_secret مش موجودين (سكراتش الاختبار).
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') and to_regproc('public.zad_cron_secret(text)') is not null then
    -- dynamic: cron.* is never parsed when pg_cron is absent (scratch databases)
    execute $job$
      select cron.unschedule('zad-or-measure-weekly') where exists (select 1 from cron.job where jobname = 'zad-or-measure-weekly')
    $job$;
    execute $job$
      select cron.schedule(
        'zad-or-measure-weekly',
        '50 6 * * 1',
        $cron$
        select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
          ),
          body := '{"action":"or_measure"}'::jsonb,
          timeout_milliseconds := 120000
        ) as request_id;
        $cron$
      )
    $job$;
  end if;
end $$;
