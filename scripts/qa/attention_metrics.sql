-- attention_metrics.sql  (dream plan item 4.2, slice A)
-- Per day (UTC), last 30 days, read-only, aggregates only, real users only (no '@example.com').
--   proactive_sends       rows in zad_attention_sends (filled only while ZAD_ATTENTION_CAP=1)
--   critical_sends        ... of those, critical
--   insights_created      zad_insights created that day
--   insights_unseen_24h   ... with seen_at null 24h after creation (only days older than 1 day count)
--   unseen_share          unseen / created. Acceptance: < 0.10
with real as (
  select id from auth.users where coalesce(email, '') not ilike '%@example.com'
), days as (
  select d::date as day from generate_series(current_date - 30, current_date, interval '1 day') d
), sends as (
  select s.sent_at::date as day, count(*) as n, count(*) filter (where s.critical) as crit
  from public.zad_attention_sends s join real r on r.id = s.user_id
  where s.sent_at >= current_date - 30 group by 1
), ins as (
  select i.created_at::date as day, count(*) as n,
         count(*) filter (where i.seen_at is null and i.created_at < now() - interval '24 hours') as unseen
  from public.zad_insights i join real r on r.id = i.user_id
  where i.created_at >= current_date - 30 group by 1
)
select d.day,
       coalesce(s.n, 0) as proactive_sends,
       coalesce(s.crit, 0) as critical_sends,
       coalesce(i.n, 0) as insights_created,
       coalesce(i.unseen, 0) as insights_unseen_24h,
       case when coalesce(i.n, 0) = 0 or d.day >= current_date then null
            else round(i.unseen::numeric / i.n, 3) end as unseen_share
from days d left join sends s using (day) left join ins i using (day)
order by d.day desc;
