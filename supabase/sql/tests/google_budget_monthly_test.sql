-- Monthly Google budget (20261234100000): after scratch_scaffold.sql, 20261233030000 and 20261234100000.
\set ON_ERROR_STOP on

do $$
declare
  v_month date := date_trunc('month', now() at time zone 'utc')::date;
  v jsonb;
begin
  -- The new caps, total 38.50, and nothing spent on the day it is deployed.
  assert (select sum(cap_usd) from public.zad_google_budget) = 38.5, 'caps must total 38.50';
  assert (select cap_usd from public.zad_google_budget where bucket = 'google_maps_paid') = 32, 'maps cap';
  assert (select cap_usd from public.zad_google_budget where bucket = 'google_llm_emergency') = 4, 'chat cap';
  assert (select sum(spent_usd) from public.zad_google_budget) = 0, 'starts at zero';

  -- A full bucket refuses.
  update public.zad_google_budget set spent_usd = 4, calls_count = 7 where bucket = 'google_llm_emergency';
  v := public.zad_google_budget_take('google_llm_emergency', 0.002);
  assert v->>'reason' = 'bucket_cap_exhausted', v::text;

  -- Status shows zero for an old month, without writing.
  update public.zad_google_budget set period_start = (v_month - interval '1 month')::date;
  v := public.zad_google_budget_status();
  assert (v->>'total_spent_usd')::numeric = 0, v::text;
  assert (v->'buckets'->'google_llm_emergency'->>'spent_usd')::numeric = 0, v::text;
  assert (v->'buckets'->'google_llm_emergency'->>'remaining_usd')::numeric = 4, v::text;
  assert (v->'buckets'->'google_llm_emergency'->>'calls_count')::int = 0, v::text;
  assert (select spent_usd from public.zad_google_budget where bucket = 'google_llm_emergency') = 4, 'status wrote';

  -- The same bucket takes again from zero in the new month.
  v := public.zad_google_budget_take('google_llm_emergency', 0.002);
  assert (v->>'allowed')::boolean, v::text;
  assert (v->>'bucket_spent_usd')::numeric = 0.002, v::text;
  assert (select calls_count = 1 and period_start = v_month
            from public.zad_google_budget where bucket = 'google_llm_emergency'), 'row not moved';

  -- The global cap ignores last month (38.50 spent then), and still counts this month.
  update public.zad_google_budget
     set spent_usd = 38.5, period_start = (v_month - interval '1 month')::date
   where bucket = 'google_maps_paid';
  v := public.zad_google_budget_take('google_tts_paid', 0.5);
  assert (v->>'allowed')::boolean, v::text;
  assert (v->>'total_spent_usd')::numeric = 0.502, v::text;
  update public.zad_google_budget set spent_usd = 38.5 where bucket = 'google_maps_paid';
  v := public.zad_google_budget_take('google_tts_paid', 0.1);
  assert v->>'reason' = 'global_cap_exhausted', v::text;

  assert not has_function_privilege('authenticated', 'public.zad_google_budget_take(text,numeric,numeric,numeric)', 'execute');
  assert not has_function_privilege('anon', 'public.zad_google_budget_status()', 'execute');
  assert has_function_privilege('service_role', 'public.zad_google_budget_status()', 'execute');
end $$;
