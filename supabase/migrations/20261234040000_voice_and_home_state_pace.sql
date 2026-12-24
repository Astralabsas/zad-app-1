-- Two queues too slow for 2,500 accounts.
--
-- 1. Voice moments: rain queued one row per account per hour and the processor runs every five minutes. Rain now queues
--    only at local hours 0, 3, ... 21 (the look-ahead is 4 hours, so no hour is missed, night included) and only for an
--    account that can be reached (a push token or a bound Telegram chat). Old skipped rain rows are deleted after 2 days.
--    While any row has waited a minute, the processor also runs every minute: 20 rows every five minutes would take four
--    hours to say good morning to 1,000 homes (reminders are read before rain, zad-brain voiceMoments.ts).
-- 2. Home state: 10 homes every five minutes is 2,880 a day, under what 1,500 active homes need. Every two minutes.
--
-- Rollback: select cron.unschedule('voice-moments-backlog');
--           select cron.schedule('home-state-refresh', '*/5 * * * *', command) from cron.job where jobname = 'home-state-refresh';
--           then re-run 20261202180000_rain_every_hour.sql (rain every hour, every active account).

select cron.schedule('home-state-refresh', '*/2 * * * *', command) from cron.job where jobname = 'home-state-refresh';

select cron.unschedule('voice-moments-backlog') where exists (select 1 from cron.job where jobname = 'voice-moments-backlog');
select cron.schedule('voice-moments-backlog', '* * * * *', $cron$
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
                 where status = 'pending' and created_at between now() - interval '6 hours' and now() - interval '1 minute');
$cron$);

create or replace function public.zad_enqueue_rain_soon(p_now timestamptz default now())
returns int
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_inserted int;
begin
  delete from public.zad_voice_moments
   where moment = 'rain_soon' and status = 'skipped' and created_at < p_now - interval '2 days';

  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select x.user_id, 'rain_soon',
         jsonb_build_object('local_date', x.local_date, 'local_hour', x.local_hour, 'time_zone', x.tz),
         'rain_soon:' || x.local_date || ':' || x.local_hour
  from (
    select au.id as user_id,
           public.zad_market_timezone(u.country) as tz,
           to_char(p_now at time zone public.zad_market_timezone(u.country), 'YYYY-MM-DD') as local_date,
           extract(hour from p_now at time zone public.zad_market_timezone(u.country))::int as local_hour
    from auth.users au
    join public.zad_users u on u.id = au.id
    where u.travel_country is null
      and (au.last_sign_in_at > p_now - interval '14 days'
       or exists (select 1 from public.zad_fcm_tokens t where t.user_id = au.id and t.updated_at > p_now - interval '14 days')
       or exists (select 1 from public.zad_chat_turns c where c.user_id = au.id and c.role = 'user' and c.created_at > p_now - interval '14 days'))
  ) x
  where x.local_hour % 3 = 0
    and (exists (select 1 from public.zad_fcm_tokens t where t.user_id = x.user_id)
      or exists (select 1 from public.telegram_bindings b
                  where b.user_id = x.user_id and b.bound_at is not null and b.chat_id is not null))
    and not exists (select 1 from public.family_members fm where fm.user_id = x.user_id and fm.role = 'child')
    and not exists (select 1 from public.zad_voice_moments m
                     where m.user_id = x.user_id and m.moment = 'rain_soon' and m.status = 'sent'
                       and m.dedupe_key like 'rain_soon:' || x.local_date || ':%')
  on conflict (user_id, dedupe_key) do nothing;
  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$function$;

revoke all on function public.zad_enqueue_rain_soon(timestamptz) from public, anon, authenticated;
