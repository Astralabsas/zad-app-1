-- ٧٫٦: القياس الأسبوعي لتوقّع التوأم (الإثنين ٠٦:٤٣ UTC). بيكتب صف في zad_forecast_measurements. مابيفتحش الفلاج.
select cron.unschedule('twin-forecast-measure') where exists (select 1 from cron.job where jobname = 'twin-forecast-measure');
select cron.schedule('twin-forecast-measure', '43 6 * * 1', $cron$
    select net.http_post(
        url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
        ),
        body := '{"action":"twin_forecast_measure","persist":true}'::jsonb,
        timeout_milliseconds := 120000
      ) as request_id;
    $cron$);
