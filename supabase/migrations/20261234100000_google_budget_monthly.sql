-- The spend counter is per UTC month (it never started over). Google's credit is $10 a month; the owner
-- chose a $40.00 monthly budget on 27/12/2026 so nearby shops get Google again: maps 32.00 (1,000 Nearby
-- Search Pro calls at list price; Google bills the first 5,000 a month at $0).
-- Caps: chat 4.00, maps 32.00, pharmacy 1.50, voice 1.00; hard cap 38.50 (their sum).
-- Rollback: supabase/sql/rollback/20261234100000_google_budget_monthly.sql

alter table public.zad_google_budget add column if not exists period_start date;

-- Existing rows start this month at ZERO on purpose: the chat bucket is full since 22 Dec, and this
-- gives customers the main brain back the day this is deployed, not on the 1st.
update public.zad_google_budget
   set period_start = date_trunc('month', now() at time zone 'utc')::date,
       spent_usd = 0, calls_count = 0, updated_at = now()
 where period_start is null;

alter table public.zad_google_budget
  alter column period_start set default date_trunc('month', now() at time zone 'utc')::date,
  alter column period_start set not null;

update public.zad_google_budget b
   set cap_usd = c.cap
  from (values
    ('google_llm_emergency', 4.000000),
    ('google_tts_paid',      1.000000),
    ('google_maps_paid',     32.000000),
    ('google_pharmacy_paid', 1.500000)
  ) as c(bucket, cap)
 where b.bucket = c.bucket;

-- As before (20261233030000): both caps are checked with all 4 rows locked in bucket order.
-- New: under that lock, a row left from an older UTC month starts again from zero first.
create or replace function public.zad_google_budget_take(
  p_bucket text,
  p_cost_usd numeric,
  p_bucket_cap_usd numeric default null,
  p_global_cap_usd numeric default 38.500000
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_global_cap numeric(12, 6) := least(coalesce(p_global_cap_usd, 38.500000), 38.500000);
  v_bucket_spent numeric(12, 6);
  v_bucket_cap numeric(12, 6);
  v_total_spent numeric(12, 6) := 0;
  v_row record;
  v_month date := date_trunc('month', now() at time zone 'utc')::date;
begin
  if p_bucket is null or p_cost_usd is null or p_cost_usd <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'invalid_request');
  end if;

  if v_global_cap <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'global_cap_exhausted');
  end if;

  -- Lock every row in bucket order first, so the month reset below cannot deadlock.
  perform 1 from public.zad_google_budget order by bucket for update;

  update public.zad_google_budget
     set spent_usd = 0, calls_count = 0, period_start = v_month, updated_at = now()
   where period_start < v_month;

  for v_row in
    select bucket, cap_usd, spent_usd
      from public.zad_google_budget
     order by bucket
     for update
  loop
    v_total_spent := v_total_spent + v_row.spent_usd;
    if v_row.bucket = p_bucket then
      v_bucket_spent := v_row.spent_usd;
      v_bucket_cap := least(v_row.cap_usd, coalesce(p_bucket_cap_usd, v_row.cap_usd));
    end if;
  end loop;

  if v_bucket_spent is null or v_bucket_cap is null then
    return jsonb_build_object('allowed', false, 'reason', 'unknown_bucket');
  end if;

  if v_bucket_cap <= 0 or v_bucket_spent + p_cost_usd > v_bucket_cap then
    return jsonb_build_object(
      'allowed', false,
      'reason', 'bucket_cap_exhausted',
      'bucket', p_bucket,
      'bucket_spent_usd', v_bucket_spent,
      'bucket_cap_usd', v_bucket_cap,
      'total_spent_usd', v_total_spent,
      'global_cap_usd', v_global_cap
    );
  end if;

  if v_total_spent + p_cost_usd > v_global_cap then
    return jsonb_build_object(
      'allowed', false,
      'reason', 'global_cap_exhausted',
      'bucket', p_bucket,
      'bucket_spent_usd', v_bucket_spent,
      'bucket_cap_usd', v_bucket_cap,
      'total_spent_usd', v_total_spent,
      'global_cap_usd', v_global_cap
    );
  end if;

  update public.zad_google_budget
     set spent_usd = spent_usd + p_cost_usd,
         calls_count = calls_count + 1,
         updated_at = now()
   where bucket = p_bucket;

  return jsonb_build_object(
    'allowed', true,
    'reason', 'ok',
    'bucket', p_bucket,
    'bucket_spent_usd', v_bucket_spent + p_cost_usd,
    'bucket_cap_usd', v_bucket_cap,
    'total_spent_usd', v_total_spent + p_cost_usd,
    'global_cap_usd', v_global_cap
  );
end;
$$;

revoke all on function public.zad_google_budget_take(text, numeric, numeric, numeric)
  from public, anon, authenticated;
grant execute on function public.zad_google_budget_take(text, numeric, numeric, numeric)
  to service_role;

create or replace function public.zad_google_budget_status()
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  with month_rows as (
    select bucket, cap_usd, updated_at,
           case when period_start < date_trunc('month', now() at time zone 'utc')::date
                then 0 else spent_usd end as spent_usd,
           case when period_start < date_trunc('month', now() at time zone 'utc')::date
                then 0 else calls_count end as calls_count
      from public.zad_google_budget
  )
  select jsonb_build_object(
    'total_credit_usd', 40.000000,
    'global_cap_usd', 38.500000,
    'total_spent_usd', coalesce((select sum(spent_usd) from month_rows), 0),
    'buckets', coalesce(
      (select jsonb_object_agg(
        bucket,
        jsonb_build_object(
          'cap_usd', cap_usd,
          'spent_usd', spent_usd,
          'remaining_usd', greatest(cap_usd - spent_usd, 0),
          'calls_count', calls_count,
          'updated_at', updated_at
        )
      ) from month_rows),
      '{}'::jsonb
    )
  );
$$;

revoke all on function public.zad_google_budget_status()
  from public, anon, authenticated;
grant execute on function public.zad_google_budget_status()
  to service_role;
