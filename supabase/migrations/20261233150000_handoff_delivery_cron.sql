-- 8.1: تسليمات وكلاء العيلة (zad_agent_handoffs) توصل في وقتها. كل ٥ دقايق، وبينادي zad-brain بس لو فيه تذكير
-- مستحق دلوقتي؛ والفلاج ZAD_FAMILY_MESH هو اللي بيسمح بالتسجيل والإرسال.
-- الرجوع: select cron.unschedule('agent-handoffs-5min');
do $cron$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'agent-handoffs-5min';
    perform cron.schedule('agent-handoffs-5min', '*/5 * * * *', $job$
      select net.http_post(
        url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
        ),
        body := '{"action":"deliver_handoffs"}'::jsonb,
        timeout_milliseconds := 55000
      )
      where exists (
        select 1 from public.zad_agent_handoffs
        where status = 'pending' and handoff_kind in ('reminder', 'calm_relay', 'alarm_request')
          and coalesce((payload ->> 'deliver_at')::timestamptz, created_at) <= now()
      );
    $job$);
  end if;
end $cron$;
