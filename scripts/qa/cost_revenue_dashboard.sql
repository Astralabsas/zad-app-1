-- 6.5 Cost vs Revenue Analytics Dashboard (Read-Only)
-- No DDL/DML. No user PII (no user_id, email, name, phone, or free-text).

-- 1. Monthly & per-country AI token usage (agent_usage)
SELECT
  date_trunc('month', au.usage_date)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  count(DISTINCT au.user_id) AS active_ai_users,
  sum(au.request_count) AS total_requests,
  sum(au.input_tokens) AS total_input_tokens,
  sum(au.output_tokens) AS total_output_tokens
FROM public.agent_usage au
LEFT JOIN public.zad_users u ON u.id = au.user_id
WHERE au.usage_date >= current_date - interval '90 days'
GROUP BY 1, 2
ORDER BY 1 DESC, total_requests DESC;

-- 2. Monthly & per-country zad-brain runs by trigger & specialist
SELECT
  date_trunc('month', br.started_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  br.trigger,
  coalesce(br.specialist, 'general') AS specialist,
  count(*) AS total_runs,
  count(*) FILTER (WHERE br.error IS NOT NULL) AS error_runs,
  sum(coalesce(br.input_tokens, 0)) AS input_tokens,
  sum(coalesce(br.output_tokens, 0)) AS output_tokens
FROM public.zad_brain_runs br
LEFT JOIN public.zad_users u ON u.id = br.user_id
WHERE br.started_at >= now() - interval '90 days'
GROUP BY 1, 2, 3, 4
ORDER BY 1 DESC, total_runs DESC;

-- 3. Active & Pro revenue/entitlement signals per country
SELECT
  coalesce(u.country, 'unknown') AS country,
  e.tier,
  count(*) AS users,
  count(*) FILTER (WHERE e.tier_expires_at > now()) AS active_paid_tier,
  count(*) FILTER (WHERE e.brain_session_expires_at > now()) AS active_brain_sessions,
  count(*) FILTER (WHERE e.media_pass_expires_at > now()) AS active_media_passes
FROM public.zad_entitlements e
LEFT JOIN public.zad_users u ON u.id = e.user_id
GROUP BY 1, 2
ORDER BY 1, users DESC;

-- 4. Ad-reward battery completions & SSV receipts per month & country
SELECT
  date_trunc('month', g.granted_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  count(*) AS ad_battery_grants,
  count(DISTINCT g.user_id) AS unique_users
FROM public.zad_ad_grants g
LEFT JOIN public.zad_users u ON u.id = g.user_id
WHERE g.granted_at >= now() - interval '90 days'
GROUP BY 1, 2
ORDER BY 1 DESC, ad_battery_grants DESC;

SELECT
  date_trunc('month', r.created_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  r.ad_unit,
  count(*) AS ssv_receipts,
  sum(coalesce(r.reward_amount, 0)) AS total_reward_amount
FROM public.zad_ad_ssv_receipts r
LEFT JOIN public.zad_users u ON u.id = r.user_id
WHERE r.created_at >= now() - interval '90 days'
GROUP BY 1, 2, 3
ORDER BY 1 DESC, ssv_receipts DESC;

-- 5. Affiliate click telemetry per month, country & source screen
SELECT
  date_trunc('month', ac.clicked_at)::date AS month,
  coalesce(u.country, 'unknown') AS country,
  coalesce(ac.source_screen, 'unknown') AS source_screen,
  count(*) AS total_clicks,
  count(DISTINCT ac.product_id) AS distinct_products
FROM public.affiliate_clicks ac
LEFT JOIN public.zad_users u ON u.id = ac.user_id
WHERE ac.clicked_at >= now() - interval '90 days'
GROUP BY 1, 2, 3
ORDER BY 1 DESC, total_clicks DESC;
