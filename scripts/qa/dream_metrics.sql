-- dream_metrics.sql  (dream plan item 0.3)
-- The measurement board: one result set of (metric text, value text).
-- READ-ONLY: a single WITH ... SELECT. No writes, no DDL, no functions created.
-- Aggregates only: no emails, names, ids or any personal data are returned.
-- Real users only: every user id whose auth.users.email ends with
-- '@example.com' (test accounts) is excluded from every metric.
--
-- How to run (production, read-only):
--   * Supabase SQL editor: paste the file and run, or
--   * MCP:  mcp__supabase__execute_sql with this file's text, or
--   * psql "$DATABASE_URL" -f scripts/qa/dream_metrics.sql
--
-- Definitions:
--   real_users            auth.users rows, email not ending '@example.com'
--   active_7d             distinct real users with a zad_chat_turns row in last 7 days
--   families              family_groups having >= 1 real family_members row
--   household_people      zad_household_members rows (incl. archived) of real users
--   insights_total        zad_insights rows of real users
--   insights_acted        ... with status = 'acted'
--   insights_pending      ... with status = 'pending' (not acted on, dismissed or marked seen)
--   insights_never_seen   ... with seen_at IS NULL
--   decisions_logged      zad_decision_log rows of real users
--   or_measurements       all zad_or_measurements rows (table has no user column)
--   users_with_memory     distinct real users with a zad_memory row
--   memory_rows           zad_memory rows of real users
--   events_30d            zad_events with occurred_at in last 30 days, real users
--   event_kinds_30d       distinct zad_events.kind in that window
--   brain_runs_failed_stuck_queued
--                         zad_brain_runs with status failed, or queued, or
--                         running for over 1 hour without finished_at
--   last_ssv_receipt      date of newest zad_ad_ssv_receipts.created_at, real users
--   affiliate_clicks_30d  affiliate_clicks with clicked_at in last 30 days, real users
--   price_index_rows      price_index rows of real users (user_id may be null = counted
--                         only if it is not a test account)
--   restock_observations  all zad_restock_observations rows (no user column, anonymous)
--   trend_surges          all zad_trend_surges rows (no user column)
WITH test_users AS (
  SELECT id FROM auth.users WHERE lower(email) LIKE '%@example.com'
),
real_users AS (
  SELECT id FROM auth.users WHERE lower(coalesce(email, '')) NOT LIKE '%@example.com'
),
ins AS (
  SELECT status, seen_at FROM public.zad_insights
  WHERE user_id IN (SELECT id FROM real_users)
),
ev AS (
  SELECT kind FROM public.zad_events
  WHERE user_id IN (SELECT id FROM real_users)
    AND occurred_at >= now() - interval '30 days'
),
mem AS (
  SELECT user_id FROM public.zad_memory
  WHERE user_id IN (SELECT id FROM real_users)
),
runs AS (
  SELECT status, started_at, finished_at FROM public.zad_brain_runs
  WHERE user_id IN (SELECT id FROM real_users)
)
SELECT metric, value FROM (
  SELECT 1 AS ord, 'real_users' AS metric, (SELECT count(*) FROM real_users)::text AS value
  UNION ALL SELECT 2, 'active_7d', (SELECT count(DISTINCT user_id) FROM public.zad_chat_turns
      WHERE created_at >= now() - interval '7 days' AND user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 3, 'families', (SELECT count(DISTINCT family_id) FROM public.family_members
      WHERE user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 4, 'household_people', (SELECT count(*) FROM public.zad_household_members
      WHERE user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 5, 'insights_total', (SELECT count(*) FROM ins)::text
  UNION ALL SELECT 6, 'insights_acted', (SELECT count(*) FROM ins WHERE status = 'acted')::text
  UNION ALL SELECT 7, 'insights_pending', (SELECT count(*) FROM ins WHERE status = 'pending')::text
  UNION ALL SELECT 7.5, 'insights_never_seen', (SELECT count(*) FROM ins WHERE seen_at IS NULL)::text
  UNION ALL SELECT 8, 'decisions_logged', (SELECT count(*) FROM public.zad_decision_log
      WHERE user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 9, 'or_measurements', (SELECT count(*) FROM public.zad_or_measurements)::text
  UNION ALL SELECT 10, 'users_with_memory', (SELECT count(DISTINCT user_id) FROM mem)::text
  UNION ALL SELECT 11, 'memory_rows', (SELECT count(*) FROM mem)::text
  UNION ALL SELECT 12, 'events_30d', (SELECT count(*) FROM ev)::text
  UNION ALL SELECT 13, 'event_kinds_30d', (SELECT count(DISTINCT kind) FROM ev)::text
  UNION ALL SELECT 14, 'brain_runs_failed_stuck_queued', (SELECT count(*) FROM runs
      WHERE status IN ('failed', 'queued')
         OR (status = 'running' AND finished_at IS NULL AND started_at < now() - interval '1 hour'))::text
  UNION ALL SELECT 15, 'last_ssv_receipt', coalesce((SELECT max(created_at)::date FROM public.zad_ad_ssv_receipts
      WHERE user_id IN (SELECT id FROM real_users))::text, 'none')
  UNION ALL SELECT 16, 'affiliate_clicks_30d', (SELECT count(*) FROM public.affiliate_clicks
      WHERE clicked_at >= now() - interval '30 days' AND user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 17, 'price_index_rows', (SELECT count(*) FROM public.price_index
      WHERE user_id IS NULL OR user_id NOT IN (SELECT id FROM test_users))::text
  UNION ALL SELECT 18, 'restock_observations', (SELECT count(*) FROM public.zad_restock_observations)::text
  UNION ALL SELECT 19, 'trend_surges', (SELECT count(*) FROM public.zad_trend_surges)::text
) m
ORDER BY ord;
