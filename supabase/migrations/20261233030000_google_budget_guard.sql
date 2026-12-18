-- Google credit hard budget guard: $10.00 total credit, $9.00 hard safety cap across 4 buckets.
-- Service-role only; atomic spend reservation via public.zad_google_budget_take().
-- Rollback:
--   drop function if exists public.zad_google_budget_take(text, numeric, numeric, numeric);
--   drop function if exists public.zad_google_budget_status();
--   drop table if exists public.zad_google_budget;

create table if not exists public.zad_google_budget (
  bucket text primary key check (
    bucket in (
      'google_pharmacy_paid',
      'google_maps_paid',
      'google_tts_paid',
      'google_llm_emergency'
    )
  ),
  cap_usd numeric(10, 6) not null check (cap_usd > 0),
  spent_usd numeric(12, 6) not null default 0 check (spent_usd >= 0),
  calls_count bigint not null default 0 check (calls_count >= 0),
  updated_at timestamptz not null default now()
);

alter table public.zad_google_budget enable row level security;
revoke all on public.zad_google_budget from public, anon, authenticated;
grant all on public.zad_google_budget to service_role;

insert into public.zad_google_budget (bucket, cap_usd) values
  ('google_pharmacy_paid', 2.000000),
  ('google_maps_paid',     2.500000),
  ('google_tts_paid',      3.500000),
  ('google_llm_emergency', 1.000000)
on conflict (bucket) do nothing;

-- Atomically checks BOTH the per-bucket cap and the $9.00 global cap before incrementing spend.
-- Locks all 4 bucket rows in deterministic bucket order so concurrent reservations across different
-- buckets can never race past the $9.00 global cap or deadlock.
create or replace function public.zad_google_budget_take(
  p_bucket text,
  p_cost_usd numeric,
  p_bucket_cap_usd numeric default null,
  p_global_cap_usd numeric default 9.000000
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_global_cap numeric(12, 6) := least(coalesce(p_global_cap_usd, 9.000000), 9.000000);
  v_bucket_spent numeric(12, 6);
  v_bucket_cap numeric(12, 6);
  v_total_spent numeric(12, 6) := 0;
  v_row record;
begin
  if p_bucket is null or p_cost_usd is null or p_cost_usd <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'invalid_request');
  end if;

  if v_global_cap <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'global_cap_exhausted');
  end if;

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
  select jsonb_build_object(
    'total_credit_usd', 10.000000,
    'global_cap_usd', 9.000000,
    'total_spent_usd', coalesce((select sum(spent_usd) from public.zad_google_budget), 0),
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
      ) from public.zad_google_budget),
      '{}'::jsonb
    )
  );
$$;

revoke all on function public.zad_google_budget_status()
  from public, anon, authenticated;
grant execute on function public.zad_google_budget_status()
  to service_role;
