-- Monthly Google AI budget. Replaces the lifetime caps of 20261233030000_google_budget_guard.sql.
--   * every bucket is per calendar month (UTC); the take starts a new month by itself and keeps the closed one
--     in zad_google_budget_history.
--   * same $9.00 hard ceiling, now per month: chat 3.50, maps 3.00, pharmacy 1.00, voice 1.50.
--   * one household (family, else the user) may spend at most $0.75 a month of the paid chat bucket.
--   * test accounts (zad_is_test_account) never spend any bucket.
-- Additive for data; service-role only.
-- Rollback (restores the lifetime guard; old functions keep working either way):
--   drop function if exists public.zad_google_budget_take(text, numeric, numeric, numeric, uuid, numeric);
--   then re-run sections "take" and "status" of 20261233030000_google_budget_guard.sql,
--   update public.zad_google_budget set cap_usd = case bucket when 'google_llm_emergency' then 1.0
--     when 'google_maps_paid' then 2.5 when 'google_pharmacy_paid' then 2.0 else 3.5 end;
--   drop function if exists public.zad_is_test_account(uuid);
--   drop table if exists public.zad_google_household_spend, public.zad_google_budget_history;
--   alter table public.zad_google_budget drop column if exists period_start;

-- Test accounts: address domains that cannot belong to a person. The only place this rule lives.
create or replace function public.zad_is_test_account(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select coalesce((
    select d = 'invalid' or d like '%.invalid'
        or d in ('example.com', 'example.org', 'example.net', 'zad-app-test.dev')
      from (select lower(split_part(u.email, '@', 2)) as d from auth.users u where u.id = p_user) x
  ), false);
$$;

revoke all on function public.zad_is_test_account(uuid) from public, anon, authenticated;
grant execute on function public.zad_is_test_account(uuid) to service_role;

-- Existing rows keep their spend until the month of their last spend is over.
alter table public.zad_google_budget add column if not exists period_start date;
update public.zad_google_budget
   set period_start = date_trunc('month', updated_at at time zone 'utc')::date
 where period_start is null;
alter table public.zad_google_budget
  alter column period_start set default date_trunc('month', now() at time zone 'utc')::date,
  alter column period_start set not null;

update public.zad_google_budget
   set cap_usd = case bucket
     when 'google_llm_emergency' then 3.50
     when 'google_maps_paid' then 3.00
     when 'google_pharmacy_paid' then 1.00
     when 'google_tts_paid' then 1.50
   end;

create table if not exists public.zad_google_budget_history (
  bucket text not null,
  period_start date not null,
  cap_usd numeric(10, 6) not null,
  spent_usd numeric(12, 6) not null,
  calls_count bigint not null,
  closed_at timestamptz not null default now(),
  primary key (bucket, period_start)
);

-- Paid chat spend of the current month per household. household_id = family_members.family_id, else the user id.
create table if not exists public.zad_google_household_spend (
  household_id uuid not null,
  period_start date not null,
  spent_usd numeric(12, 6) not null default 0 check (spent_usd >= 0),
  calls_count bigint not null default 0,
  primary key (household_id, period_start)
);

alter table public.zad_google_budget_history enable row level security;
alter table public.zad_google_household_spend enable row level security;
revoke all on public.zad_google_budget_history, public.zad_google_household_spend from public, anon, authenticated;
grant all on public.zad_google_budget_history, public.zad_google_household_spend to service_role;

-- The old 4-argument form goes: with it, a call without p_user would be ambiguous.
drop function if exists public.zad_google_budget_take(text, numeric, numeric, numeric);

create or replace function public.zad_google_budget_take(
  p_bucket text,
  p_cost_usd numeric,
  p_bucket_cap_usd numeric default null,
  p_global_cap_usd numeric default 9.000000,
  p_user uuid default null,
  p_household_cap_usd numeric default null
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_global_cap numeric(12, 6) := least(coalesce(p_global_cap_usd, 9.000000), 9.000000);
  v_month date := date_trunc('month', now() at time zone 'utc')::date;
  v_household_cap numeric(12, 6) := case when p_household_cap_usd >= 0 then least(p_household_cap_usd, 9) else 0.75 end;
  v_household uuid;
  v_household_spent numeric(12, 6);
  v_bucket_spent numeric(12, 6);
  v_bucket_cap numeric(12, 6);
  v_total_spent numeric(12, 6) := 0;
  v_row record;
begin
  if p_bucket is null or p_cost_usd is null or p_cost_usd <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'invalid_request');
  end if;

  if p_user is not null and public.zad_is_test_account(p_user) then
    return jsonb_build_object('allowed', false, 'reason', 'test_account');
  end if;

  if v_global_cap <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'global_cap_exhausted');
  end if;

  -- Every take locks all bucket rows in the same order: the month rollover, the caps and the household
  -- counter below are all serialised by this lock.
  perform 1 from public.zad_google_budget order by bucket for update;

  insert into public.zad_google_budget_history (bucket, period_start, cap_usd, spent_usd, calls_count)
  select bucket, period_start, cap_usd, spent_usd, calls_count
    from public.zad_google_budget
   where period_start < v_month
  on conflict (bucket, period_start) do nothing;
  if found then
    update public.zad_google_budget
       set spent_usd = 0, calls_count = 0, period_start = v_month, updated_at = now()
     where period_start < v_month;
    delete from public.zad_google_household_spend where period_start < v_month;
  end if;

  for v_row in select bucket, cap_usd, spent_usd from public.zad_google_budget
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
      'allowed', false, 'reason', 'bucket_cap_exhausted', 'bucket', p_bucket,
      'bucket_spent_usd', v_bucket_spent, 'bucket_cap_usd', v_bucket_cap,
      'total_spent_usd', v_total_spent, 'global_cap_usd', v_global_cap
    );
  end if;

  if v_total_spent + p_cost_usd > v_global_cap then
    return jsonb_build_object(
      'allowed', false, 'reason', 'global_cap_exhausted', 'bucket', p_bucket,
      'bucket_spent_usd', v_bucket_spent, 'bucket_cap_usd', v_bucket_cap,
      'total_spent_usd', v_total_spent, 'global_cap_usd', v_global_cap
    );
  end if;

  if p_bucket = 'google_llm_emergency' and p_user is not null then
    v_household := coalesce((
      select family_id from public.family_members
       where user_id = p_user and family_id is not null
       order by is_home desc, created_at, family_id
       limit 1
    ), p_user);
    select spent_usd into v_household_spent
      from public.zad_google_household_spend
     where household_id = v_household and period_start = v_month;
    if coalesce(v_household_spent, 0) + p_cost_usd > v_household_cap then
      return jsonb_build_object('allowed', false, 'reason', 'household_cap_exhausted', 'bucket', p_bucket);
    end if;
    insert into public.zad_google_household_spend as h (household_id, period_start, spent_usd, calls_count)
    values (v_household, v_month, p_cost_usd, 1)
    on conflict (household_id, period_start)
    do update set spent_usd = h.spent_usd + excluded.spent_usd, calls_count = h.calls_count + 1;
  end if;

  update public.zad_google_budget
     set spent_usd = spent_usd + p_cost_usd,
         calls_count = calls_count + 1,
         updated_at = now()
   where bucket = p_bucket;

  return jsonb_build_object(
    'allowed', true, 'reason', 'ok', 'bucket', p_bucket,
    'bucket_spent_usd', v_bucket_spent + p_cost_usd, 'bucket_cap_usd', v_bucket_cap,
    'total_spent_usd', v_total_spent + p_cost_usd, 'global_cap_usd', v_global_cap
  );
end;
$$;

revoke all on function public.zad_google_budget_take(text, numeric, numeric, numeric, uuid, numeric)
  from public, anon, authenticated;
grant execute on function public.zad_google_budget_take(text, numeric, numeric, numeric, uuid, numeric)
  to service_role;

-- A month that is over but not yet rolled (no take since) reads as zero.
create or replace function public.zad_google_budget_status()
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  with m as (select date_trunc('month', now() at time zone 'utc')::date as month),
  b as (
    select bucket, cap_usd, updated_at,
           case when period_start < m.month then 0 else spent_usd end as spent_usd,
           case when period_start < m.month then 0 else calls_count end as calls_count
      from public.zad_google_budget, m
  )
  select jsonb_build_object(
    'period_start', (select month from m),
    'total_credit_usd', 10.000000,
    'global_cap_usd', 9.000000,
    'total_spent_usd', coalesce((select sum(spent_usd) from b), 0),
    'buckets', coalesce(
      (select jsonb_object_agg(bucket, jsonb_build_object(
        'cap_usd', cap_usd,
        'spent_usd', spent_usd,
        'remaining_usd', greatest(cap_usd - spent_usd, 0),
        'calls_count', calls_count,
        'updated_at', updated_at
      )) from b),
      '{}'::jsonb
    )
  );
$$;

revoke all on function public.zad_google_budget_status() from public, anon, authenticated;
grant execute on function public.zad_google_budget_status() to service_role;
