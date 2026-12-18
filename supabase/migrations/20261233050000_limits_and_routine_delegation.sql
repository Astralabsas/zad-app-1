-- 6.1 Member & Family Usage Limits + 7.6 Opt-In Routine Delegation.
-- Idempotent migration creating:
--   1. public.zad_member_usage_limits + public.zad_check_member_limit(...) RPC
--   2. public.zad_routine_delegations + public.zad_revoke_routine_delegation(...) RPC
-- Strict RLS:
--   * zad_member_usage_limits: members read own/family limits; only adult family admins
--     (or solo adult owner) and service_role write; zero child writes.
--   * zad_routine_delegations: owner/adult family admin only; minors/children blocked on
--     money/bills/health/pharmacy scopes; instant revoke sets enabled=false, revoked_at=now().
-- Rollback:
--   drop function if exists public.zad_revoke_routine_delegation(uuid);
--   drop function if exists public.zad_check_member_limit(uuid, uuid, numeric, text, boolean, timestamptz);
--   drop trigger if exists trg_zad_routine_delegations_guard on public.zad_routine_delegations;
--   drop function if exists public.zad_routine_delegations_guard();
--   drop function if exists public.zad_routine_is_restricted_scope(text);
--   drop trigger if exists trg_zad_member_usage_limits_guard on public.zad_member_usage_limits;
--   drop function if exists public.zad_member_usage_limits_guard();
--   drop function if exists public.zad_caller_is_family_admin(uuid);
--   drop function if exists public.zad_caller_is_minor(uuid);
--   drop table if exists public.zad_routine_delegations;
--   drop table if exists public.zad_member_usage_limits;

-- ── Shared caller safety helpers (always bind to auth.uid()) ────────────────

create or replace function public.zad_caller_is_minor(p_family_id uuid default null)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select case
    when auth.uid() is null then false
    else coalesce(public.zad_is_minor_user(auth.uid()), false)
      or exists (
        select 1
        from public.family_members fm
        where fm.user_id = auth.uid()
          and (p_family_id is null or fm.family_id = p_family_id)
          and (
            lower(coalesce(fm.role, '')) = 'child'
            or lower(coalesce(fm.member_kind, '')) in ('child', 'teen')
          )
      )
  end;
$$;
revoke all on function public.zad_caller_is_minor(uuid) from public, anon;
grant execute on function public.zad_caller_is_minor(uuid) to authenticated, service_role;

create or replace function public.zad_caller_is_family_admin(p_family_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select p_family_id is not null
    and auth.uid() is not null
    and not public.zad_caller_is_minor(p_family_id)
    and exists (
      select 1
      from public.family_members fm
      where fm.family_id = p_family_id
        and fm.user_id = auth.uid()
        and lower(coalesce(fm.role, '')) in ('admin', 'head', 'owner', 'parent')
    );
$$;
revoke all on function public.zad_caller_is_family_admin(uuid) from public, anon;
grant execute on function public.zad_caller_is_family_admin(uuid) to authenticated, service_role;

-- ── 6.1 Per-member & per-family usage limits ────────────────────────────────

create table if not exists public.zad_member_usage_limits (
  id uuid primary key default gen_random_uuid(),
  family_id uuid,
  user_id uuid references auth.users(id) on delete cascade,
  scope text not null default 'member' check (scope in ('member', 'family')),
  daily_usd_cap numeric(12, 6) check (daily_usd_cap is null or daily_usd_cap >= 0),
  monthly_usd_cap numeric(12, 6) check (monthly_usd_cap is null or monthly_usd_cap >= 0),
  daily_calls_cap integer check (daily_calls_cap is null or daily_calls_cap >= 0),
  monthly_calls_cap integer check (monthly_calls_cap is null or monthly_calls_cap >= 0),
  soft_warn_pct numeric(5, 2) not null default 80.00 check (soft_warn_pct > 0 and soft_warn_pct <= 100),
  enabled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    (scope = 'member' and user_id is not null)
    or (scope = 'family' and family_id is not null and user_id is null)
  )
);

create unique index if not exists idx_zad_member_usage_limits_member
  on public.zad_member_usage_limits (user_id)
  where scope = 'member' and user_id is not null;

create unique index if not exists idx_zad_member_usage_limits_family
  on public.zad_member_usage_limits (family_id)
  where scope = 'family' and family_id is not null;

create index if not exists idx_zad_member_usage_limits_family_lookup
  on public.zad_member_usage_limits (family_id, scope, enabled)
  where family_id is not null;

create or replace function public.zad_member_usage_limits_guard()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is not null and public.zad_caller_is_minor(new.family_id) then
    raise exception 'child_usage_limit_write_forbidden' using errcode = '42501';
  end if;

  if new.scope = 'member' and new.family_id is not null then
    if not exists (
      select 1 from public.family_members fm
      where fm.family_id = new.family_id
        and fm.user_id = new.user_id
    ) then
      raise exception 'member_not_in_family' using errcode = '23503';
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.zad_member_usage_limits_guard() from public, anon, authenticated;

drop trigger if exists trg_zad_member_usage_limits_guard on public.zad_member_usage_limits;
create trigger trg_zad_member_usage_limits_guard
  before insert or update on public.zad_member_usage_limits
  for each row execute function public.zad_member_usage_limits_guard();

alter table public.zad_member_usage_limits enable row level security;

drop policy if exists zad_member_usage_limits_select on public.zad_member_usage_limits;
create policy zad_member_usage_limits_select
  on public.zad_member_usage_limits
  for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      family_id is not null
      and exists (
        select 1 from public.family_members fm
        where fm.family_id = zad_member_usage_limits.family_id
          and fm.user_id = auth.uid()
      )
    )
  );

drop policy if exists zad_member_usage_limits_insert on public.zad_member_usage_limits;
create policy zad_member_usage_limits_insert
  on public.zad_member_usage_limits
  for insert
  to authenticated
  with check (
    not public.zad_caller_is_minor(family_id)
    and (
      (
        family_id is not null
        and public.zad_caller_is_family_admin(family_id)
      )
      or (
        scope = 'member'
        and family_id is null
        and user_id = auth.uid()
      )
    )
  );

drop policy if exists zad_member_usage_limits_update on public.zad_member_usage_limits;
create policy zad_member_usage_limits_update
  on public.zad_member_usage_limits
  for update
  to authenticated
  using (
    not public.zad_caller_is_minor(family_id)
    and (
      (
        family_id is not null
        and public.zad_caller_is_family_admin(family_id)
      )
      or (
        scope = 'member'
        and family_id is null
        and user_id = auth.uid()
      )
    )
  )
  with check (
    not public.zad_caller_is_minor(family_id)
    and (
      (
        family_id is not null
        and public.zad_caller_is_family_admin(family_id)
      )
      or (
        scope = 'member'
        and family_id is null
        and user_id = auth.uid()
      )
    )
  );

drop policy if exists zad_member_usage_limits_delete on public.zad_member_usage_limits;
create policy zad_member_usage_limits_delete
  on public.zad_member_usage_limits
  for delete
  to authenticated
  using (
    not public.zad_caller_is_minor(family_id)
    and (
      (
        family_id is not null
        and public.zad_caller_is_family_admin(family_id)
      )
      or (
        scope = 'member'
        and family_id is null
        and user_id = auth.uid()
      )
    )
  );

grant select, insert, update, delete on public.zad_member_usage_limits to authenticated, service_role;

-- Evaluates member + family usage totals from zad_usage_ledger against active caps.
-- Preserves:
--   * 100% free unmetered routine spend logging (p_is_routine_spend = true)
--   * Family Care / Medication Safety exemption (medicines, doses, health/care plans, emergencies)
create or replace function public.zad_check_member_limit(
  p_user uuid,
  p_family_id uuid default null,
  p_estimated_cost_usd numeric default 0,
  p_feature text default null,
  p_is_routine_spend boolean default false,
  p_now timestamptz default now()
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_caller uuid := auth.uid();
  v_family_id uuid;
  v_est_cost numeric(12, 6) := greatest(coalesce(p_estimated_cost_usd, 0), 0);
  v_feat text := lower(btrim(coalesce(p_feature, '')));
  v_member_lim record;
  v_family_lim record;
  v_member_daily_usd numeric(12, 6) := 0;
  v_member_daily_calls bigint := 0;
  v_member_monthly_usd numeric(12, 6) := 0;
  v_member_monthly_calls bigint := 0;
  v_family_daily_usd numeric(12, 6) := 0;
  v_family_daily_calls bigint := 0;
  v_family_monthly_usd numeric(12, 6) := 0;
  v_family_monthly_calls bigint := 0;
  v_day_start timestamptz := date_trunc('day', coalesce(p_now, now()));
  v_month_start timestamptz := date_trunc('month', coalesce(p_now, now()));
  v_warnings jsonb := '[]'::jsonb;
  v_breach_scope text := null;
  v_breach_dim text := null;
begin
  if p_user is null then
    return jsonb_build_object('allowed', false, 'status', 'invalid_request', 'reason', 'missing_user');
  end if;

  if v_caller is not null then
    if v_caller <> p_user then
      if p_family_id is null
         or not public.zad_caller_is_family_admin(p_family_id)
         or not exists (
           select 1 from public.family_members fm
           where fm.family_id = p_family_id
             and fm.user_id = p_user
         ) then
        raise exception 'forbidden_limit_check' using errcode = '42501';
      end if;
    elsif p_family_id is not null then
      if not exists (
        select 1 from public.family_members fm
        where fm.family_id = p_family_id
          and fm.user_id = p_user
      ) then
        raise exception 'forbidden_limit_check' using errcode = '42501';
      end if;
    end if;
  end if;

  -- Invariant 1: routine spend logging is always 100% free and unmetered.
  if coalesce(p_is_routine_spend, false)
     or v_feat in ('routine_spend', 'spend_log', 'log_expense', 'log_transaction', 'money_logged', 'expense_log') then
    return jsonb_build_object(
      'allowed', true,
      'status', 'exempt',
      'exemption', 'routine_spend_free',
      'warnings', '[]'::jsonb
    );
  end if;

  -- Invariant 2: Family Care & Medication Safety are never hard-blocked.
  if v_feat in (
    'emergency', 'emergency_card', 'emergency_alert',
    'pharmacy_radar', 'pharmacy_signal', 'pharmacy',
    'medicine', 'medicines', 'medicine_scan', 'medicine_price', 'prescription',
    'dose', 'doses', 'dose_reminder', 'dose_missed', 'dose_due',
    'health', 'care_plan', 'care_plans', 'care_check', 'glucose', 'insulin', 'family_care'
  ) then
    return jsonb_build_object(
      'allowed', true,
      'status', 'exempt',
      'exemption', 'family_care_safety',
      'warnings', '[]'::jsonb
    );
  end if;

  v_family_id := coalesce(
    p_family_id,
    (select fm.family_id from public.family_members fm where fm.user_id = p_user limit 1)
  );

  select *
    into v_member_lim
  from public.zad_member_usage_limits
  where scope = 'member'
    and user_id = p_user
    and enabled = true
  limit 1;

  if v_family_id is not null then
    select *
      into v_family_lim
    from public.zad_member_usage_limits
    where scope = 'family'
      and family_id = v_family_id
      and enabled = true
    limit 1;
  end if;

  if v_member_lim.id is null and v_family_lim.id is null then
    return jsonb_build_object(
      'allowed', true,
      'status', 'unlimited',
      'enabled', false,
      'warnings', '[]'::jsonb
    );
  end if;

  if v_member_lim.id is not null then
    select
      coalesce(sum(case when at >= v_day_start then coalesce(cost_usd, 0) else 0 end), 0),
      coalesce(count(*) filter (where at >= v_day_start), 0),
      coalesce(sum(coalesce(cost_usd, 0)), 0),
      coalesce(count(*), 0)
      into v_member_daily_usd, v_member_daily_calls, v_member_monthly_usd, v_member_monthly_calls
    from public.zad_usage_ledger
    where user_id = p_user
      and at >= v_month_start
      and at <= coalesce(p_now, now());

    if v_member_lim.daily_usd_cap is not null and (v_member_daily_usd + v_est_cost) > v_member_lim.daily_usd_cap then
      v_breach_scope := 'member';
      v_breach_dim := 'daily_usd';
    elsif v_member_lim.monthly_usd_cap is not null and (v_member_monthly_usd + v_est_cost) > v_member_lim.monthly_usd_cap then
      v_breach_scope := 'member';
      v_breach_dim := 'monthly_usd';
    elsif v_member_lim.daily_calls_cap is not null and (v_member_daily_calls + 1) > v_member_lim.daily_calls_cap then
      v_breach_scope := 'member';
      v_breach_dim := 'daily_calls';
    elsif v_member_lim.monthly_calls_cap is not null and (v_member_monthly_calls + 1) > v_member_lim.monthly_calls_cap then
      v_breach_scope := 'member';
      v_breach_dim := 'monthly_calls';
    end if;

    if v_member_lim.daily_usd_cap is not null and v_member_lim.daily_usd_cap > 0
       and ((v_member_daily_usd + v_est_cost) * 100.0 / v_member_lim.daily_usd_cap) >= v_member_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'member', 'dimension', 'daily_usd'));
    end if;
    if v_member_lim.monthly_usd_cap is not null and v_member_lim.monthly_usd_cap > 0
       and ((v_member_monthly_usd + v_est_cost) * 100.0 / v_member_lim.monthly_usd_cap) >= v_member_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'member', 'dimension', 'monthly_usd'));
    end if;
    if v_member_lim.daily_calls_cap is not null and v_member_lim.daily_calls_cap > 0
       and ((v_member_daily_calls + 1) * 100.0 / v_member_lim.daily_calls_cap) >= v_member_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'member', 'dimension', 'daily_calls'));
    end if;
    if v_member_lim.monthly_calls_cap is not null and v_member_lim.monthly_calls_cap > 0
       and ((v_member_monthly_calls + 1) * 100.0 / v_member_lim.monthly_calls_cap) >= v_member_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'member', 'dimension', 'monthly_calls'));
    end if;
  end if;

  if v_family_lim.id is not null then
    select
      coalesce(sum(case when at >= v_day_start then coalesce(cost_usd, 0) else 0 end), 0),
      coalesce(count(*) filter (where at >= v_day_start), 0),
      coalesce(sum(coalesce(cost_usd, 0)), 0),
      coalesce(count(*), 0)
      into v_family_daily_usd, v_family_daily_calls, v_family_monthly_usd, v_family_monthly_calls
    from public.zad_usage_ledger
    where household_id = v_family_id
      and at >= v_month_start
      and at <= coalesce(p_now, now());

    if v_breach_scope is null then
      if v_family_lim.daily_usd_cap is not null and (v_family_daily_usd + v_est_cost) > v_family_lim.daily_usd_cap then
        v_breach_scope := 'family';
        v_breach_dim := 'daily_usd';
      elsif v_family_lim.monthly_usd_cap is not null and (v_family_monthly_usd + v_est_cost) > v_family_lim.monthly_usd_cap then
        v_breach_scope := 'family';
        v_breach_dim := 'monthly_usd';
      elsif v_family_lim.daily_calls_cap is not null and (v_family_daily_calls + 1) > v_family_lim.daily_calls_cap then
        v_breach_scope := 'family';
        v_breach_dim := 'daily_calls';
      elsif v_family_lim.monthly_calls_cap is not null and (v_family_monthly_calls + 1) > v_family_lim.monthly_calls_cap then
        v_breach_scope := 'family';
        v_breach_dim := 'monthly_calls';
      end if;
    end if;

    if v_family_lim.daily_usd_cap is not null and v_family_lim.daily_usd_cap > 0
       and ((v_family_daily_usd + v_est_cost) * 100.0 / v_family_lim.daily_usd_cap) >= v_family_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'family', 'dimension', 'daily_usd'));
    end if;
    if v_family_lim.monthly_usd_cap is not null and v_family_lim.monthly_usd_cap > 0
       and ((v_family_monthly_usd + v_est_cost) * 100.0 / v_family_lim.monthly_usd_cap) >= v_family_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'family', 'dimension', 'monthly_usd'));
    end if;
    if v_family_lim.daily_calls_cap is not null and v_family_lim.daily_calls_cap > 0
       and ((v_family_daily_calls + 1) * 100.0 / v_family_lim.daily_calls_cap) >= v_family_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'family', 'dimension', 'daily_calls'));
    end if;
    if v_family_lim.monthly_calls_cap is not null and v_family_lim.monthly_calls_cap > 0
       and ((v_family_monthly_calls + 1) * 100.0 / v_family_lim.monthly_calls_cap) >= v_family_lim.soft_warn_pct then
      v_warnings := v_warnings || jsonb_build_array(jsonb_build_object('scope', 'family', 'dimension', 'monthly_calls'));
    end if;
  end if;

  if v_breach_scope is not null then
    return jsonb_build_object(
      'allowed', false,
      'status', 'hard_limit_reached',
      'breached_scope', v_breach_scope,
      'breached_dimension', v_breach_dim,
      'warnings', v_warnings,
      'member_usage', jsonb_build_object(
        'daily_usd', v_member_daily_usd,
        'monthly_usd', v_member_monthly_usd,
        'daily_calls', v_member_daily_calls,
        'monthly_calls', v_member_monthly_calls
      ),
      'family_usage', jsonb_build_object(
        'daily_usd', v_family_daily_usd,
        'monthly_usd', v_family_monthly_usd,
        'daily_calls', v_family_daily_calls,
        'monthly_calls', v_family_monthly_calls
      )
    );
  end if;

  return jsonb_build_object(
    'allowed', true,
    'status', case when jsonb_array_length(v_warnings) > 0 then 'soft_warning' else 'ok' end,
    'warnings', v_warnings,
    'member_usage', jsonb_build_object(
      'daily_usd', v_member_daily_usd,
      'monthly_usd', v_member_monthly_usd,
      'daily_calls', v_member_daily_calls,
      'monthly_calls', v_member_monthly_calls
    ),
    'family_usage', jsonb_build_object(
      'daily_usd', v_family_daily_usd,
      'monthly_usd', v_family_monthly_usd,
      'daily_calls', v_family_daily_calls,
      'monthly_calls', v_family_monthly_calls
    )
  );
end;
$$;

revoke all on function public.zad_check_member_limit(uuid, uuid, numeric, text, boolean, timestamptz)
  from public, anon;
grant execute on function public.zad_check_member_limit(uuid, uuid, numeric, text, boolean, timestamptz)
  to authenticated, service_role;

-- ── 7.6 Opt-in routine delegations ──────────────────────────────────────────

create or replace function public.zad_routine_is_restricted_scope(p_scope text)
returns boolean
language sql
immutable
as $$
  select lower(btrim(coalesce(p_scope, ''))) in ('money', 'bills', 'health', 'pharmacy');
$$;

create table if not exists public.zad_routine_delegations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  family_id uuid,
  rule_kind text not null check (
    rule_kind in ('recurring_staple', 'scheduled_reminder', 'bill_check', 'pantry_restock', 'chore_nudge')
  ),
  scope text not null check (
    scope in ('pantry', 'shopping', 'reminders', 'chores', 'money', 'bills', 'health', 'pharmacy')
  ),
  title text not null check (length(btrim(title)) between 2 and 160),
  schedule_cron text check (schedule_cron is null or length(btrim(schedule_cron)) between 5 and 80),
  config jsonb not null default '{}'::jsonb,
  requires_confirm boolean not null default true,
  enabled boolean not null default false,
  revoked_at timestamptz,
  last_run_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (revoked_at is null or enabled = false)
);

create index if not exists idx_zad_routine_delegations_user_active
  on public.zad_routine_delegations (user_id, enabled)
  where revoked_at is null;

create index if not exists idx_zad_routine_delegations_family
  on public.zad_routine_delegations (family_id, enabled)
  where family_id is not null;

create or replace function public.zad_routine_delegations_guard()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner_is_minor boolean;
begin
  if new.revoked_at is not null then
    new.enabled := false;
  end if;

  if new.family_id is not null then
    if not exists (
      select 1 from public.family_members fm
      where fm.family_id = new.family_id
        and fm.user_id = new.user_id
    ) then
      raise exception 'member_not_in_family' using errcode = '23503';
    end if;
  end if;

  if public.zad_routine_is_restricted_scope(new.scope) then
    v_owner_is_minor := coalesce(public.zad_is_minor_user(new.user_id), false)
      or exists (
        select 1
        from public.family_members fm
        where fm.user_id = new.user_id
          and (new.family_id is null or fm.family_id = new.family_id)
          and (
            lower(coalesce(fm.role, '')) = 'child'
            or lower(coalesce(fm.member_kind, '')) in ('child', 'teen')
          )
      );

    if v_owner_is_minor or (auth.uid() is not null and public.zad_caller_is_minor(new.family_id)) then
      raise exception 'minor_routine_restricted_scope_forbidden' using errcode = '42501';
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.zad_routine_delegations_guard() from public, anon, authenticated;

drop trigger if exists trg_zad_routine_delegations_guard on public.zad_routine_delegations;
create trigger trg_zad_routine_delegations_guard
  before insert or update on public.zad_routine_delegations
  for each row execute function public.zad_routine_delegations_guard();

alter table public.zad_routine_delegations enable row level security;

drop policy if exists zad_routine_delegations_select on public.zad_routine_delegations;
create policy zad_routine_delegations_select
  on public.zad_routine_delegations
  for select
  to authenticated
  using (
    user_id = auth.uid()
    or (
      family_id is not null
      and public.zad_caller_is_family_admin(family_id)
    )
  );

drop policy if exists zad_routine_delegations_insert on public.zad_routine_delegations;
create policy zad_routine_delegations_insert
  on public.zad_routine_delegations
  for insert
  to authenticated
  with check (
    (
      user_id = auth.uid()
      or (
        family_id is not null
        and public.zad_caller_is_family_admin(family_id)
      )
    )
    and not (
      public.zad_routine_is_restricted_scope(scope)
      and public.zad_caller_is_minor(family_id)
    )
  );

drop policy if exists zad_routine_delegations_update on public.zad_routine_delegations;
create policy zad_routine_delegations_update
  on public.zad_routine_delegations
  for update
  to authenticated
  using (
    user_id = auth.uid()
    or (
      family_id is not null
      and public.zad_caller_is_family_admin(family_id)
    )
  )
  with check (
    (
      user_id = auth.uid()
      or (
        family_id is not null
        and public.zad_caller_is_family_admin(family_id)
      )
    )
    and not (
      public.zad_routine_is_restricted_scope(scope)
      and public.zad_caller_is_minor(family_id)
    )
  );

drop policy if exists zad_routine_delegations_delete on public.zad_routine_delegations;
create policy zad_routine_delegations_delete
  on public.zad_routine_delegations
  for delete
  to authenticated
  using (
    user_id = auth.uid()
    or (
      family_id is not null
      and public.zad_caller_is_family_admin(family_id)
    )
  );

grant select, insert, update, delete on public.zad_routine_delegations to authenticated, service_role;

-- Instant revoke RPC: sets enabled = false, revoked_at = now() atomically for owner or family admin.
create or replace function public.zad_revoke_routine_delegation(p_rule_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_caller uuid := auth.uid();
  v_row record;
  v_revoked_at timestamptz := now();
begin
  if p_rule_id is null then
    return jsonb_build_object('ok', false, 'reason', 'missing_rule_id');
  end if;

  select id, user_id, family_id, revoked_at
    into v_row
  from public.zad_routine_delegations
  where id = p_rule_id
  for update;

  if v_row.id is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  if v_caller is not null
     and v_caller <> v_row.user_id
     and not public.zad_caller_is_family_admin(v_row.family_id) then
    raise exception 'forbidden_routine_revoke' using errcode = '42501';
  end if;

  update public.zad_routine_delegations
     set enabled = false,
         revoked_at = coalesce(revoked_at, v_revoked_at),
         updated_at = v_revoked_at
   where id = p_rule_id
   returning revoked_at into v_revoked_at;

  return jsonb_build_object(
    'ok', true,
    'id', p_rule_id,
    'enabled', false,
    'revoked_at', v_revoked_at
  );
end;
$$;

revoke all on function public.zad_revoke_routine_delegation(uuid) from public, anon;
grant execute on function public.zad_revoke_routine_delegation(uuid) to authenticated, service_role;
