-- zad_diag_cron_health timed out twice on 2026-12-06 (20:45, 23:15 UTC): "canceling statement due to
-- statement timeout" (ops_alert read_failed). It materialized up to 30,000 job_run_details rows
-- (~4.4 s alone) and ranked them per job.
--
-- Measured on prod (read-only EXPLAIN ANALYZE): a per-job LATERAL "order by runid desc limit 3" was
-- rejected (8.3 s: backward pkey scan filters by jobid, discarding ~15,000 rows per job). Kept shape:
-- ONE materialized pass over the same 30,000-runid / 8-day window (~150 ms), one group by jobid for
-- failed_24h/runs_24h, row_number() for the top 3 per job with the message cleaning applied only to
-- those rows. morning_candidates is an EXISTS-based count. Same signature, grants and JSON shape.

create or replace function public.zad_diag_cron_health()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'cron'
as $function$
declare
  v_jobs jsonb;
  v_candidates int;
begin
  with m as (
    select coalesce(max(x.runid), 0) as v from cron.job_run_details x
  ), d as materialized (
    select r.jobid, r.status, r.start_time, r.return_message, r.runid
    from cron.job_run_details r, m
    where r.runid > m.v - 30000
      and r.start_time > now() - interval '8 days'
  ), agg as (
    select d.jobid,
           count(*) filter (where d.status = 'failed' and d.start_time > now() - interval '24 hours') as failed_24h,
           count(*) filter (where d.start_time > now() - interval '24 hours') as runs_24h
    from d group by d.jobid
  ), top3 as (
    select * from (
      select d.*, row_number() over (partition by d.jobid order by d.runid desc) as rn from d
    ) q where q.rn <= 3
  ), rc as (
    select t.jobid,
           jsonb_agg(jsonb_build_object(
             'status', t.status,
             'at', t.start_time,
             'msg', left(regexp_replace(
                       regexp_replace(coalesce(t.return_message, ''), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}', '<id>', 'g'),
                       '[^ -~]', '', 'g'), 160)
           ) order by t.runid desc) as recent
    from top3 t group by t.jobid
  )
  select coalesce(jsonb_agg(x order by x.jobname), '[]'::jsonb) into v_jobs
  from (
    select j.jobname, j.schedule, j.active,
           coalesce(a.failed_24h, 0) as failed_24h,
           coalesce(a.runs_24h, 0) as runs_24h,
           coalesce(rc.recent, '[]'::jsonb) as recent
    from cron.job j
    left join agg a on a.jobid = j.jobid
    left join rc on rc.jobid = j.jobid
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
