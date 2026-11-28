-- P3.5: كرون تقرير تغطية نطاق التوقعات الأسبوعي للمالك. zad-telegram-bot ?job=forecast_report بيقرر (مرة كل ٦ أيام،
-- ومن غير بيانات مابيبعتش) وبيبعت لشات الأدمن بس. الحالة في zad_admin_alert_log (kind='forecast_report').
-- الإثنين ٠٦:٠٠ UTC. نفس نمط ops-alert-15min.
select cron.unschedule('forecast-report-weekly') where exists (select 1 from cron.job where jobname = 'forecast-report-weekly');
select cron.schedule('forecast-report-weekly', '0 6 * * 1', $cron$
    select net.http_post(
        url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=forecast_report',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'X-Realtime-Push-Secret', public.zad_cron_secret('zad_realtime_push_secret')
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 30000
      ) as request_id;
    $cron$);
