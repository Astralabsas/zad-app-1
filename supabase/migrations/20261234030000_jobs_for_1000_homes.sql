-- The morning and night jobs for 2,500 accounts: sixty runs, one a minute for an hour, instead of ten runs.
-- zad-brain dailyBrain.ts paces each run under the platform's 30 function-to-function calls a minute. A body without
-- `parts` keeps the old ten runs, so the function and this file may reach production in either order.
--
-- zad_active_user_ids is now read a page at a time (the API returns at most 1,000 rows), so it needs a stable order.
--
-- Rollback: run supabase/migrations/20261233900000_jobs_in_parts_and_alarm.sql again for the two schedules (that file
-- can run twice). The order in zad_active_user_ids can stay.

select cron.unschedule('nightly-dream-reflection') where exists (select 1 from cron.job where jobname = 'nightly-dream-reflection');
select cron.schedule('nightly-dream-reflection', '* 3 * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := jsonb_build_object('action', 'nightly_dream_reflection', 'part', extract(minute from now())::int, 'parts', 60),
    timeout_milliseconds := 55000
  ) as request_id;
$cron$);

select cron.unschedule('brain-daily-analysis') where exists (select 1 from cron.job where jobname = 'brain-daily-analysis');
select cron.schedule('brain-daily-analysis', '* 4 * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := jsonb_build_object('action', 'run_daily_brain', 'part', extract(minute from now())::int, 'parts', 60),
    timeout_milliseconds := 55000
  ) as request_id;
$cron$);

create or replace function public.zad_active_user_ids(p_days integer default 7)
returns setof uuid
language sql
stable
security definer
set search_path to 'public'
as $function$
  with since as (select now() - make_interval(days => greatest(1, coalesce(p_days, 7))) as t)
  select distinct u.id
    from zad_users u, since
   where u.id <> 'a11ce000-0000-4000-8000-00000000a11a'
     and not public.zad_account_silent(u.id)
     and (
       u.created_at > since.t
       or exists (select 1 from zad_chat_turns c where c.user_id = u.id and c.role = 'user' and c.created_at > since.t)
       or exists (select 1 from zad_transactions x where x.user_id = u.id and x.created_at > since.t)
       or exists (select 1 from zad_notification_ingest_events e where e.user_id = u.id and e.created_at > since.t)
       or exists (select 1 from agent_actions a where a.user_id = u.id and a.created_at > since.t)
       or exists (select 1 from zad_inventory i where i.user_id = u.id and i.created_at > since.t)
       or exists (select 1 from zad_pharmacy_items p where p.user_id = u.id and p.created_at > since.t)
       or exists (select 1 from telegram_checkin_prompts k where k.user_id = u.id and k.answered_at > since.t)
       or exists (select 1 from zad_fcm_tokens f where f.user_id = u.id and f.updated_at > since.t)
     )
   order by 1;
$function$;
