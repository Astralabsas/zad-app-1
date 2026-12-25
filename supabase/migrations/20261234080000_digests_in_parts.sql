-- The last five jobs that went through every home in one request now run in parts (1,000 homes, 150 s per run).
-- Same part = same home/family: functions read `part`/`parts`; a call without them still handles everyone.
--   telegram-checkin-daily              '20,50 15-21 * * *' -> every minute, 20 parts: each account three times an hour, so also in the last 20 minutes before midnight
--   telegram-subscription-alerts-daily  '0 9 * * *'         -> 09:00-09:19, 20 parts
--   attention-evening-digest            '5 * * * *'         -> :05-:24 of every hour, 20 parts
--   family-morning-digest               '10 5 * * *'        -> 05:10-05:29, 20 parts
--   parent-digest-weekly                '0 9 * * 5'         -> Friday 09:00-09:19, 20 parts
--
-- `zad_job_sends`: one row per message of a job that had no log of its own, so a part that runs twice sends once.
-- CI pushes this before it deploys the functions, and the old code handles everyone on every call. So for the jobs
-- that had no "already sent" guard, only the first part runs until the new code writes its 'ready' row.
--
-- Rollback: reschedule the five jobs as in 20261024213500 (check-ins), 20260905150000 (subscriptions, parent),
-- 20261232180100 (evening) and 20261128270100 (family). Do that BEFORE rolling a function back to older code.
-- The table may stay; `drop table public.zad_job_sends;` only after the old functions are live.

create table if not exists public.zad_job_sends (
  job        text not null,
  user_id    uuid references auth.users(id) on delete cascade, -- null only on 'ready' rows
  ref        text not null default '',
  day        date not null,
  created_at timestamptz not null default now(),
  unique nulls not distinct (job, user_id, ref, day)
);
alter table public.zad_job_sends enable row level security;
revoke all on public.zad_job_sends from public, anon, authenticated;
grant select, insert, update, delete on public.zad_job_sends to service_role;

do $$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobname) from cron.job where jobname in (
      'telegram-checkin-daily', 'telegram-subscription-alerts-daily', 'attention-evening-digest',
      'family-morning-digest', 'parent-digest-weekly');

    perform cron.schedule(
      'telegram-checkin-daily',
      '* 15-21 * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=daily_checkins',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'X-Checkin-Cron-Secret', public.zad_cron_secret('zad_checkin_cron_secret')
          ),
          body := jsonb_build_object('part', extract(minute from now())::int % 20, 'parts', 20),
          timeout_milliseconds := 55000
        ) as request_id;
      $cron$
    );

    perform cron.schedule(
      'telegram-subscription-alerts-daily',
      '0-19 9 * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=subscription_alerts',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'X-Subscription-Cron-Secret', public.zad_cron_secret('zad_subscription_cron_secret')
          ),
          body := jsonb_build_object('part', extract(minute from now())::int, 'parts', 20),
          timeout_milliseconds := 55000
        ) as request_id
      where extract(minute from now())::int = 0
        or exists (select 1 from public.zad_job_sends where job = 'ready' and ref = 'subscription_alerts');
      $cron$
    );

    perform cron.schedule(
      'attention-evening-digest',
      '5-24 * * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
          ),
          body := jsonb_build_object('action', 'run_attention_digest', 'part', extract(minute from now())::int - 5, 'parts', 20),
          timeout_milliseconds := 55000
        ) as request_id;
      $cron$
    );

    perform cron.schedule(
      'family-morning-digest',
      '10-29 5 * * *',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
          ),
          body := jsonb_build_object('action', 'run_family_digest', 'part', extract(minute from now())::int - 10, 'parts', 20),
          timeout_milliseconds := 55000
        ) as request_id
      where extract(minute from now())::int = 10
        or exists (select 1 from public.zad_job_sends where job = 'ready' and ref = 'family_digest');
      $cron$
    );

    perform cron.schedule(
      'parent-digest-weekly',
      '0-19 9 * * 5',
      $cron$
      select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/parent-digest',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'X-Parent-Digest-Cron-Secret', public.zad_cron_secret('zad_parent_digest_cron_secret')
          ),
          body := jsonb_build_object('part', extract(minute from now())::int, 'parts', 20),
          timeout_milliseconds := 55000
        ) as request_id
      where extract(minute from now())::int = 0
        or exists (select 1 from public.zad_job_sends where job = 'ready' and ref = 'parent_digest');
      $cron$
    );
  end if;
end
$$;
