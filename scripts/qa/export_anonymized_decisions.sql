-- 7.7 Anonymized Decision & Outcome Export (Read-Only)
-- Privacy: NO user_id, NO family_id, NO names, NO raw free-text PII.
-- Enforces k-anonymity floor: HAVING COUNT(DISTINCT fm.family_id) >= 3.

-- 1. Financial/household decisions & outcomes aggregated by month, country, kind, and outcome
SELECT
  date_trunc('month', dl.decided_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  dl.kind,
  coalesce(dl.outcome, 'pending') AS outcome,
  coalesce(dl.result, 'unreviewed') AS result,
  count(*) AS decision_count,
  round(avg(dl.monthly_cost)::numeric, 2) AS avg_monthly_cost,
  round(avg(dl.monthly_income_change)::numeric, 2) AS avg_monthly_income_change,
  round(avg(dl.one_time_cost)::numeric, 2) AS avg_one_time_cost,
  round(avg(dl.result_value)::numeric, 2) AS avg_result_value
FROM public.zad_decision_log dl
INNER JOIN public.family_members fm ON fm.user_id = dl.user_id
LEFT JOIN public.zad_users u ON u.id = dl.user_id
WHERE dl.decided_at >= now() - interval '180 days'
GROUP BY 1, 2, 3, 4, 5
HAVING count(DISTINCT fm.family_id) >= 3
ORDER BY 1 DESC, decision_count DESC;

-- 2. Proactive insight engagement & dismissal rates (k-anonymized)
SELECT
  date_trunc('month', i.created_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  i.kind,
  coalesce(i.surface, 'unknown') AS surface,
  coalesce(i.action_type, 'none') AS action_type,
  i.status,
  coalesce(i.dismiss_reason, 'none') AS dismiss_reason,
  count(*) AS insight_count,
  round(avg(i.confidence)::numeric, 3) AS avg_confidence
FROM public.zad_insights i
INNER JOIN public.family_members fm ON fm.user_id = i.user_id
LEFT JOIN public.zad_users u ON u.id = i.user_id
WHERE i.created_at >= now() - interval '180 days'
GROUP BY 1, 2, 3, 4, 5, 6, 7
HAVING count(DISTINCT fm.family_id) >= 3
ORDER BY 1 DESC, insight_count DESC;

-- 3. Guardian proactive notification outcomes (k-anonymized)
SELECT
  date_trunc('month', go.delivered_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  go.kind,
  count(*) AS delivered_count,
  count(*) FILTER (WHERE go.acted_within_2h) AS acted_2h_count,
  count(*) FILTER (WHERE go.replied_within_day) AS replied_day_count,
  count(*) FILTER (WHERE go.dismissed) AS dismissed_count
FROM public.zad_guardian_outcomes go
INNER JOIN public.family_members fm ON fm.user_id = go.user_id
LEFT JOIN public.zad_users u ON u.id = go.user_id
WHERE go.delivered_at >= now() - interval '180 days'
GROUP BY 1, 2, 3
HAVING count(DISTINCT fm.family_id) >= 3
ORDER BY 1 DESC, delivered_count DESC;
