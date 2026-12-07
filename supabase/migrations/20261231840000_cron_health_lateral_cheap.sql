-- zad_diag_cron_health timed out twice on 2026-12-06 (20:45, 23:15 UTC): "canceling statement due to
-- statement timeout" (ops_alert read_failed). It materialized up to 30,000 job_run_details rows
-- (~4.4 s alone) and ranked them per job.
--
-- Now: (1) failed_24h / runs_24h come from ONE grouped pass over a 6,000-runid window (about 38 h of
-- runs) filtered to 24 h; (2) recent[3] per job is a LATERAL "order by runid desc limit 3" on the
-- primary key, so busy jobs stop after 3 rows (rare jobs walk back at most 30,000 runids / 8 days);
-- (3) morning_candidates is an EXISTS-based count. Same signature, grants and JSON shape.

create or replace function public.zad_diag_cron_health()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'cron'
as $function$
declare
  v_jobs jsonb;
  v_candidates int;
  v_max bigint;
begin
  select max(x.runid) into v_max from cron.job_run_details x;

  with agg as (
    select r.jobid,
           count(*) filter (where r.status = 'failed') as failed_24h,
           count(*) as runs_24h
    from cron.job_run_details r
    where r.runid > coalesce(v_max, 0) - 6000
      and r.start_time > now() - interval '24 hours'
    group by r.jobid
  )
  select coalesce(jsonb_agg(x order by x.jobname), '[]'::jsonb) into v_jobs
  from (
    select j.jobname, j.schedule, j.active,
           coalesce(a.failed_24h, 0) as failed_24h,
           coalesce(a.runs_24h, 0) as runs_24h,
           coalesce(rc.recent, '[]'::jsonb) as recent
    from cron.job j
    left join agg a on a.jobid = j.jobid
    left join lateral (
      select jsonb_agg(jsonb_build_object(
               'status', t.status,
               'at', t.start_time,
               'msg', left(regexp_replace(
                         regexp_replace(coalesce(t.return_message, ''), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}', '<id>', 'g'),
                         '[^ -~]', '', 'g'), 160)
             ) order by t.runid desc) as recent
      from (
        select r.status, r.start_time, r.return_message, r.runid
        from cron.job_run_details r
        where r.jobid = j.jobid
          and r.runid > coalesce(v_max, 0) - 30000
          and r.start_time > now() - interval '8 days'
        order by r.runid desc
        limit 3
      ) t
    ) rc on true
  ) x;

  select count(*) into v_candidates
  from public.zad_users u
  where exists (
    select 1 from auth.users au
    where au.id = u.id
      and (au.last_sign_in_at > now() - interval '14 days'
           or exists (select 1 from public.zad_fcm_tokens t
                      where t.user_id = au.id and t.updated_at > now() - interval '14 days'))
  );

  return jsonb_build_object('jobs', v_jobs, 'morning_candidates', v_candidates);
end;
$function$;

revoke all on function public.zad_diag_cron_health() from public, anon, authenticated;
grant execute on function public.zad_diag_cron_health() to service_role;
