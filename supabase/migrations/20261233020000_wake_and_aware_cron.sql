-- Hourly proactive wake-and-aware tick (35 minutes past each hour).
-- Behind ZAD_WAKE_SUGGEST / ZAD_AWARE (the action returns flag_off when disabled).
-- Guarded by pg_extension check so scratch SQL tests pass when pg_cron is absent.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule('wake-and-aware-hourly')
    where exists (select 1 from cron.job where jobname = 'wake-and-aware-hourly');

    perform cron.schedule(
      'wake-and-aware-hourly',
      '35 * * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
          ),
          body := '{"action":"run_wake_suggestions"}'::jsonb,
          timeout_milliseconds := 55000
        ) as request_id;
      $cron$
    );
  end if;
end
$$;
