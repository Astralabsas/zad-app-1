-- خطوة ٣: عقل بيسأل عقل. نوع تسليم جديد 'agent_ask' (السؤال والرد جوه payload؛ الحالات الموجودة كفاية).
-- الرجوع: delete from public.zad_agent_handoffs where handoff_kind = 'agent_ask'; ثم أعد الشرط من 20261233250000_handoff_errand.sql.
alter table public.zad_agent_handoffs drop constraint if exists zad_agent_handoffs_handoff_kind_check;
alter table public.zad_agent_handoffs add constraint zad_agent_handoffs_handoff_kind_check check (
  handoff_kind in ('reminder', 'appointment_bind', 'alarm_request', 'calm_relay', 'coparent_sync', 'errand', 'agent_ask')
);

-- الكرون لازم يصحّى على agent_ask المؤجل لهدوء المستلم.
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
        where status = 'pending' and handoff_kind in ('reminder', 'calm_relay', 'alarm_request', 'coparent_sync', 'errand', 'agent_ask')
          and coalesce((payload ->> 'deliver_at')::timestamptz, created_at) <= now()
      );
    $job$);
  end if;
end $cron$;
