-- Undoes the daily-jobs part of 20261233900000 (docs/agent/RELEASE_1455.md says when and how). Not a migration.
-- It goes out in the same PR as the code revert: old code ignores 'part', so with ten runs left it would take every
-- account ten times.
select cron.unschedule('nightly-dream-reflection') where exists (select 1 from cron.job where jobname = 'nightly-dream-reflection');
select cron.schedule('nightly-dream-reflection', '17 3 * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := '{"action":"nightly_dream_reflection"}'::jsonb,
    timeout_milliseconds := 55000
  ) as request_id;
$cron$);

select cron.unschedule('brain-daily-analysis') where exists (select 1 from cron.job where jobname = 'brain-daily-analysis');
select cron.schedule('brain-daily-analysis', '53 4 * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := '{"action":"run_daily_brain"}'::jsonb,
    timeout_milliseconds := 55000
  ) as request_id;
$cron$);
