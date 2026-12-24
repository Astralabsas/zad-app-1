-- Two daily jobs lost accounts in silence, and the alarm that should have said so failed too (23/12/2026).
--
-- 1. nightly-dream-reflection and brain-daily-analysis called the brain once for everybody. Supabase refuses the 31st
--    function-to-function call of a chain inside a minute (30 of 82 accounts done) and stops a worker after 150 s
--    (24 of 35 done). Now ten runs, one a minute, each with a tenth of the accounts (zad-brain dailyBrain.ts).
-- 2. zad_diag_cron_health timed out 26 times of 96 a day: it reads a history of 94,006 rows. A job that runs every few
--    minutes now keeps one day of successful runs; failures and the other jobs keep 14 days (about 13,400 rows).
-- 3. A cron counts as succeeded once its call is queued, so zad_diag_http_calls says what the call answered.
--
-- Rollback: docs/agent/RELEASE_1455.md. The schedules first (supabase/sql/rollback/20261233900000_jobs_whole_again.sql);
-- the new pruning can stay.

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
$cron$);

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
$cron$);

create or replace function public.zad_prune_cron_history(p_keep interval default interval '14 days')
returns integer
language plpgsql
security definer
set search_path to 'public', 'cron'
as $function$
declare
  v_n integer;
begin
  delete from cron.job_run_details d
   where d.end_time < now() - p_keep
      or (d.status = 'succeeded'
          and d.end_time < now() - interval '1 day'
          and d.jobid in (select j.jobid from cron.job j where j.schedule ~ '^(\*|\*/[0-9]+) \* \* \* \*$'));
  get diagnostics v_n = row_count;
  return v_n;
end;
$function$;

select cron.unschedule('cron-history-prune-daily') where exists (select 1 from cron.job where jobname = 'cron-history-prune-daily');
select cron.unschedule('cron-history-prune') where exists (select 1 from cron.job where jobname = 'cron-history-prune');
select cron.schedule('cron-history-prune', '37 */6 * * *', $cron$ select public.zad_prune_cron_history(); $cron$);

create or replace function public.zad_diag_http_calls()
returns jsonb
language sql
stable
security definer
set search_path to 'public', 'net'
as $function$
  with calls as (
    select coalesce(r.timed_out, false) or r.error_msg is not null or coalesce(r.status_code, 500) >= 400 as bad,
           left(regexp_replace(concat_ws(' ', r.status_code, r.error_msg, r.content),
                '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}', '<id>', 'g'), 80) as said
      from net._http_response r
     where r.created > now() - interval '6 hours'
  )
  select jsonb_build_object(
    'total', count(*),
    'failed', count(*) filter (where bad),
    'sample', mode() within group (order by said) filter (where bad)
  ) from calls;
$function$;

revoke all on function public.zad_diag_http_calls() from public, anon, authenticated;
grant execute on function public.zad_diag_http_calls() to service_role;
