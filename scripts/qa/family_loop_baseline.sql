-- family_loop_baseline.sql: is the family loop unused, or was it never reachable?
-- READ-ONLY, aggregates only. Run it in the Supabase SQL editor.
-- Test accounts are both '@example.com' and '@zad-qa.invalid'.
WITH real_users AS (
  SELECT id FROM auth.users
  WHERE lower(coalesce(email, '')) NOT LIKE '%@example.com'
    AND lower(coalesce(email, '')) NOT LIKE '%@zad-qa.invalid'
),
fam AS (
  SELECT family_id, count(DISTINCT user_id) AS people FROM public.family_members
  WHERE user_id IN (SELECT id FROM real_users) AND family_id IS NOT NULL
  GROUP BY family_id
),
h AS (
  SELECT * FROM public.zad_agent_handoffs WHERE from_user_id IN (SELECT id FROM real_users)
),
turns AS (
  SELECT DISTINCT user_id FROM public.zad_chat_turns
  WHERE created_at >= now() - interval '7 days' AND user_id IN (SELECT id FROM real_users)
)
SELECT * FROM (
  SELECT 1 AS ord, 'real_users' AS metric, (SELECT count(*) FROM real_users)::text AS value
  UNION ALL SELECT 2, 'families_with_2_or_more', (SELECT count(*) FROM fam WHERE people >= 2)::text
  UNION ALL SELECT 3, 'families_with_2_or_more_active_7d', (SELECT count(*) FROM (
      SELECT m.family_id FROM public.family_members m JOIN turns t ON t.user_id = m.user_id
      WHERE m.family_id IS NOT NULL GROUP BY m.family_id HAVING count(DISTINCT m.user_id) >= 2) x)::text
  UNION ALL SELECT 4, 'handoffs_all_time', (SELECT count(*) FROM h)::text
  UNION ALL SELECT 5, 'errands_all_time', (SELECT count(*) FROM h WHERE handoff_kind = 'errand')::text
  UNION ALL SELECT 6, 'errands_done', (SELECT count(*) FROM h WHERE handoff_kind = 'errand' AND status = 'done')::text
  UNION ALL SELECT 7, 'errands_ended_without_result', (SELECT count(*) FROM h WHERE handoff_kind = 'errand'
      AND status IN ('declined', 'expired', 'unavailable', 'approval_declined'))::text
  UNION ALL SELECT 8, 'first_handoff', coalesce((SELECT min(created_at)::date FROM h)::text, 'none')
  UNION ALL SELECT 9, 'purchase_approvals', (SELECT count(*) FROM public.zad_purchase_approvals
      WHERE user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 10, 'decisions_logged', (SELECT count(*) FROM public.zad_decision_log
      WHERE user_id IN (SELECT id FROM real_users))::text
  UNION ALL SELECT 11, 'decisions_with_result', (SELECT count(*) FROM public.zad_decision_log
      WHERE user_id IN (SELECT id FROM real_users) AND outcome IS NOT NULL)::text
  UNION ALL SELECT 12, 'savings_rows', (SELECT count(*) FROM public.zad_saving_events
      WHERE user_id IN (SELECT id FROM real_users))::text
) m ORDER BY ord;
