-- 4.1: optional decision-record columns on zad_insights (all nullable; nothing reads them as required).
-- 4.7: hourly tick for run_wake_suggestions (behind ZAD_WAKE_SUGGEST; the action returns flag_off otherwise).
-- Rollback: unset ZAD_WAKE_SUGGEST; select cron.unschedule('wake-suggestions');
-- alter table public.zad_insights drop column reasons, drop column confidence, drop column alternatives;
alter table public.zad_insights
  add column if not exists reasons text[],
  add column if not exists confidence real,
  add column if not exists alternatives text[];

select cron.unschedule('wake-suggestions')
where exists (select 1 from cron.job where jobname = 'wake-suggestions');

select cron.schedule(
  'wake-suggestions',
  '10 * * * *',
  $$
  select net.http_post(
      url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body := '{"action":"run_wake_suggestions"}'::jsonb,
      timeout_milliseconds := 55000
    ) as request_id;
  $$
);
