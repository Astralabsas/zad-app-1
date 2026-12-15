-- 4.2 slice C: hourly tick; the action sends the evening digest to users whose local time is 20:00 or later (once a day each).
-- Behind ZAD_ATTENTION_CAP (the action returns flag_off). Same pattern as family-morning-digest.
select cron.unschedule('attention-evening-digest')
where exists (select 1 from cron.job where jobname = 'attention-evening-digest');

select cron.schedule(
  'attention-evening-digest',
  '5 * * * *',
  $$
  select net.http_post(
      url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body := '{"action":"run_attention_digest"}'::jsonb,
      timeout_milliseconds := 55000
    ) as request_id;
  $$
);
