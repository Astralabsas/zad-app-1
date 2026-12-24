-- Two queues too slow for 2,500 accounts.
--
-- 1. Voice moments: rain queues one row per account per hour and the processor runs every five minutes. While rain rows
--    wait, it now also runs every minute (reminders are read first, zad-brain voiceMoments.ts).
-- 2. Home state: 10 homes every five minutes is 2,880 a day, under what 1,500 active homes need. Every two minutes.
--
-- Rollback: select cron.unschedule('voice-moments-rain-backlog');
--           select cron.schedule('home-state-refresh', '*/5 * * * *', command) from cron.job where jobname = 'home-state-refresh';

select cron.schedule('home-state-refresh', '*/2 * * * *', command) from cron.job where jobname = 'home-state-refresh';

select cron.unschedule('voice-moments-rain-backlog') where exists (select 1 from cron.job where jobname = 'voice-moments-rain-backlog');
select cron.schedule('voice-moments-rain-backlog', '* * * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := '{"action":"process_voice_moments"}'::jsonb,
    timeout_milliseconds := 55000
  ) as request_id
  where exists (select 1 from public.zad_voice_moments
                 where status = 'pending' and moment = 'rain_soon' and created_at > now() - interval '6 hours');
$cron$);
