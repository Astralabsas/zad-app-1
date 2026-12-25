-- Puts the jobs back as they were before 20261234030000 ... 20261234080000. Not a migration until it is needed.
-- How: one PR that reverts the function code only, KEEPS those migration files (deleting them stops `supabase db push`), and adds
-- this text as a new migration, which CI pushes before the functions. The 'ready' rows go first: with them the cron would call
-- twenty parts and the old code would handle everyone twenty times.
delete from public.zad_job_sends where job = 'ready';
select cron.unschedule('voice-moments-backlog') where exists (select 1 from cron.job where jobname = 'voice-moments-backlog');
select cron.schedule('home-state-refresh', '*/5 * * * *', command) from cron.job where jobname = 'home-state-refresh';

-- 20261233900000_jobs_in_parts_and_alarm.sql
select cron.unschedule('nightly-dream-reflection') where exists (select 1 from cron.job where jobname = 'nightly-dream-reflection');
select cron.schedule('nightly-dream-reflection', '17-26 3 * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := jsonb_build_object('action', 'nightly_dream_reflection', 'part', extract(minute from now())::int % 10),
    timeout_milliseconds := 55000
  ) as request_id;
$cron$
);

-- 20261233900000_jobs_in_parts_and_alarm.sql
select cron.unschedule('brain-daily-analysis') where exists (select 1 from cron.job where jobname = 'brain-daily-analysis');
select cron.schedule('brain-daily-analysis', '50-59 4 * * *', $cron$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
    ),
    body := jsonb_build_object('action', 'run_daily_brain', 'part', extract(minute from now())::int % 10),
    timeout_milliseconds := 55000
  ) as request_id;
$cron$
);

-- 20260929220000_update_behavior_profile_cron_secret.sql
select cron.unschedule('update-behavior-profile-daily') where exists (select 1 from cron.job where jobname = 'update-behavior-profile-daily');
select cron.schedule(
  'update-behavior-profile-daily',
  '0 23 * * *',
  $job$
  select net.http_post(
      url:='https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/update-behavior-profile',
      headers:=jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body:='{}'::jsonb,
      timeout_milliseconds:=60000
    ) as request_id;
  $job$
);

-- 20261232200000_decision_record_wake_cron.sql
select cron.unschedule('wake-suggestions') where exists (select 1 from cron.job where jobname = 'wake-suggestions');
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

-- 20261233020000_wake_and_aware_cron.sql
select cron.unschedule('wake-and-aware-hourly') where exists (select 1 from cron.job where jobname = 'wake-and-aware-hourly');
select cron.schedule(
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

-- 20261024213500_night_one_message.sql
select cron.unschedule('telegram-checkin-daily') where exists (select 1 from cron.job where jobname = 'telegram-checkin-daily');
select cron.schedule(
    'telegram-checkin-daily',
    '20,50 15-21 * * *',
    $job$
    select net.http_post(
        url:='https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=daily_checkins',
        headers:=jsonb_build_object(
          'Content-Type', 'application/json',
          'X-Checkin-Cron-Secret', public.zad_cron_secret('zad_checkin_cron_secret')
        ),
        body:='{}'::jsonb,
        timeout_milliseconds:=55000
      ) as request_id;
    $job$
);

-- 20260905150000_cron_secrets_to_vault.sql
select cron.unschedule('telegram-subscription-alerts-daily') where exists (select 1 from cron.job where jobname = 'telegram-subscription-alerts-daily');
select cron.schedule(
  'telegram-subscription-alerts-daily',
  '0 9 * * *',
  $job$
  select net.http_post(
      url:='https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=subscription_alerts',
      headers:=jsonb_build_object(
        'Content-Type', 'application/json',
        'X-Subscription-Cron-Secret', public.zad_cron_secret('zad_subscription_cron_secret')
      ),
      body:='{}'::jsonb,
      timeout_milliseconds:=55000
    ) as request_id;
  $job$
);

-- 20261232180100_attention_digest_cron.sql
select cron.unschedule('attention-evening-digest') where exists (select 1 from cron.job where jobname = 'attention-evening-digest');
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

-- 20261128270100_family_digest_cron.sql
select cron.unschedule('family-morning-digest') where exists (select 1 from cron.job where jobname = 'family-morning-digest');
select cron.schedule(
  'family-morning-digest',
  '10 5 * * *',
  $$
  select net.http_post(
      url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body := '{"action":"run_family_digest"}'::jsonb,
      timeout_milliseconds := 55000
    ) as request_id;
  $$
);

-- 20260905150000_cron_secrets_to_vault.sql
select cron.unschedule('parent-digest-weekly') where exists (select 1 from cron.job where jobname = 'parent-digest-weekly');
select cron.schedule(
  'parent-digest-weekly',
  '0 9 * * 5',
  $job$
  select net.http_post(
    url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/parent-digest',
    headers := jsonb_build_object(
      'X-Parent-Digest-Cron-Secret', public.zad_cron_secret('zad_parent_digest_cron_secret'),
      'Content-Type', 'application/json'
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 55000
  );
  $job$
);
