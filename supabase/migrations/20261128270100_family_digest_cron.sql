-- P2.8: كرون موجز الصبح (جدول السجل في 20261128270000، منفصل عشان تست SQL ما يحتاجش pg_cron).
-- ٠٥:١٠ UTC (٧:١٠ القاهرة)، بعد التحليل اليومي (٠٤:٥٣). نفس نمط brain-daily-analysis.
select cron.unschedule('family-morning-digest')
where exists (select 1 from cron.job where jobname = 'family-morning-digest');

select cron.schedule(
  'family-morning-digest',
  '10 5 * * *',
  $$
  select net.http_post(
      url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body := '{"action":"run_family_digest"}'::jsonb,
      timeout_milliseconds := 55000
    ) as request_id;
  $$
);
