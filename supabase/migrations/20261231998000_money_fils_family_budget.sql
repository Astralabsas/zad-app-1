-- 1.7 (rest): fils precision for the two bodies #1140 skipped. Only round(x,2) changed, nothing else:
--   * zad_intent_family (body of 20261231100000): rewards, targets, limits, amounts -> zad_round_money(p_uid, x).
--   * zad_budget_state_legacy (body of 20261231993000): money figures -> round(x, zad_money_decimals(currency)); velocity stays 4.
-- Rollback: re-apply 20261231100000 (zad_intent_family) and 20261231993000 (zad_budget_state_legacy). No data change.

create or replace function public.zad_intent_family(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_alias_new text;
  v_emoji_new text;
  v_payload jsonb := p_payload;
  v_family uuid;
  v_me public.family_members%rowtype;
  v_target public.family_members%rowtype;
  v_assignee uuid;
  v_title text;
  v_amount numeric;
  v_reward numeric;
  v_minutes int;
  v_due text;
  v_month text;
  v_text text;
  v_start timestamptz;
  v_end timestamptz;
  v_event uuid;
  v_date timestamptz;
  v_type text;
  v_season text;
  v_badge text;
  v_daily numeric;
  v_weekly numeric;
  v_dislikes text[];
  v_likes text[];
  v_row_id uuid;
  v_before jsonb;
  v_fund public.sinking_funds%rowtype;
  v_pref public.family_chore_preferences%rowtype;
begin
  if p_kind in ('family.custody_delegated', 'family.custody_delegation_accepted', 'family.custody_delegation_declined',
                'family.custody_delegation_stopped') then
    return public.zad_intent_custody_delegation(p_uid, p_kind, p_payload);
  end if;
  if p_kind in ('family.custody_proposed', 'family.custody_confirmed', 'family.custody_declined', 'family.custody_stopped') then
    return public.zad_intent_custody(p_uid, p_kind, p_payload);
  end if;
  if p_kind in ('family.link_invited', 'family.link_accepted', 'family.link_revoked') then
    return public.zad_intent_home_link(p_uid, p_kind, p_payload);
  end if;
  if p_kind not in ('family.chore_added', 'family.chore_pref_set', 'family.goal_added', 'family.spend_limits_set',
                    'family.fund_added', 'family.fund_contributed', 'family.challenge_added',
                    'family.member_profile_set') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  -- العيلة: من family_id في النية، أو (للنوعين اللي بيشاوروا على صف) من الصف نفسه. وبتتقفل على عضوية p_uid.
  if p_kind in ('family.spend_limits_set', 'family.member_profile_set') then
    begin
      select * into v_target from public.family_members where id = (v_payload ->> 'member_id')::uuid;
    exception when others then
      v_target := null;
    end;
    v_family := v_target.family_id;
  elsif p_kind = 'family.fund_contributed' then
    begin
      select * into v_fund from public.sinking_funds where id = (v_payload ->> 'fund_id')::uuid for update;
    exception when others then
      v_fund := null;
    end;
    v_family := v_fund.family_id;
  else
    begin
      v_family := (v_payload ->> 'family_id')::uuid;
    exception when others then
      v_family := null;
    end;
  end if;
  if v_family is not null then
    select * into v_me from public.family_members where family_id = v_family and user_id = p_uid limit 1;
  end if;
  if v_me.id is null then
    -- عيلة غيري بتتقرا زي ما هي مش موجودة.
    return jsonb_build_object('ok', false, 'reason',
      case p_kind when 'family.fund_contributed' then 'fund_not_found'
                  when 'family.spend_limits_set' then 'member_not_found'
                  when 'family.member_profile_set' then 'member_not_found'
                  else 'not_in_family' end);
  end if;

  if p_kind = 'family.chore_added' then
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 1 and 200 then
      return jsonb_build_object('ok', false, 'reason', 'title_invalid');
    end if;
    begin
      v_reward := public.zad_round_money(p_uid, coalesce(nullif(v_payload ->> 'reward', ''), '0')::numeric);
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'reward_invalid');
    end;
    if v_reward < 0 then
      return jsonb_build_object('ok', false, 'reason', 'negative_reward');
    elsif v_reward > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    elsif v_reward > 0 and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'only_admins_set_rewards');
    end if;
    if nullif(v_payload ->> 'minutes', '') is not null then
      begin
        v_minutes := (v_payload ->> 'minutes')::numeric::int;
      exception when others then
        v_minutes := null;
      end;
      if v_minutes is null or v_minutes not between 1 and 600 then
        return jsonb_build_object('ok', false, 'reason', 'minutes_invalid');
      end if;
    end if;
    v_due := nullif(btrim(coalesce(v_payload ->> 'due_date', '')), '');
    if length(coalesce(v_due, '')) > 40 then
      return jsonb_build_object('ok', false, 'reason', 'due_date_invalid');
    end if;
    begin
      v_assignee := (v_payload ->> 'assigned_to')::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'assignee_not_in_family');
    end;
    if v_assignee is null or not exists (select 1 from public.family_members where id = v_assignee and family_id = v_family) then
      return jsonb_build_object('ok', false, 'reason', 'assignee_not_in_family');
    end if;
    insert into public.family_chores (family_id, assigned_to, title, due_date, reward_amount, minutes)
    values (v_family, v_assignee, v_title, v_due, v_reward, v_minutes)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(c) from public.family_chores c where c.id = v_row_id));

  elsif p_kind = 'family.chore_pref_set' then
    begin
      select * into v_target from public.family_members
       where id = (v_payload ->> 'member_id')::uuid and family_id = v_family;
    exception when others then
      v_target := null;
    end;
    if v_target.id is null then
      return jsonb_build_object('ok', false, 'reason', 'member_not_found');
    elsif v_target.user_id is distinct from p_uid and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    end if;
    begin
      v_minutes := (v_payload ->> 'minutes_per_week')::numeric::int;
    exception when others then
      v_minutes := null;
    end;
    if v_minutes is null or v_minutes not between 0 and 2000 then
      return jsonb_build_object('ok', false, 'reason', 'minutes_invalid');
    end if;
    if jsonb_typeof(v_payload -> 'dislikes') is distinct from 'array' or jsonb_typeof(v_payload -> 'likes') is distinct from 'array'
       or jsonb_array_length(v_payload -> 'dislikes') > 20 or jsonb_array_length(v_payload -> 'likes') > 20
       or exists (select 1 from jsonb_array_elements(v_payload -> 'dislikes') e where jsonb_typeof(e) <> 'string' or length(e #>> '{}') > 80)
       or exists (select 1 from jsonb_array_elements(v_payload -> 'likes') e where jsonb_typeof(e) <> 'string' or length(e #>> '{}') > 80) then
      return jsonb_build_object('ok', false, 'reason', 'list_invalid');
    end if;
    select coalesce(array_agg(e #>> '{}'), '{}') into v_dislikes from jsonb_array_elements(v_payload -> 'dislikes') e;
    select coalesce(array_agg(e #>> '{}'), '{}') into v_likes from jsonb_array_elements(v_payload -> 'likes') e;
    select * into v_pref from public.family_chore_preferences where member_id = v_target.id for update;
    insert into public.family_chore_preferences (member_id, family_id, minutes_per_week, dislikes, likes, updated_at)
    values (v_target.id, v_family, v_minutes, v_dislikes, v_likes, now())
    on conflict (member_id) do update
      set minutes_per_week = excluded.minutes_per_week, dislikes = excluded.dislikes, likes = excluded.likes,
          updated_at = excluded.updated_at;
    v_row_id := v_target.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id,
      'before', case when v_pref.member_id is null then null else to_jsonb(v_pref) end,
      'after', (select to_jsonb(p) from public.family_chore_preferences p where p.member_id = v_target.id));

  elsif p_kind = 'family.goal_added' then
    -- أهداف العيلة مقفولة على القاصر (minor_blind_budget، P2.5): الباب بيرفض زي RLS.
    if public.zad_is_minor_user(p_uid) then
      return jsonb_build_object('ok', false, 'reason', 'minor_no_budget');
    end if;
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'target_amount')::numeric);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    v_month := coalesce(v_payload ->> 'month_year', '');
    if v_month !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' then
      return jsonb_build_object('ok', false, 'reason', 'month_invalid');
    end if;
    v_text := nullif(btrim(coalesce(v_payload ->> 'reward_suggestion', '')), '');
    if length(coalesce(v_text, '')) > 300 then
      return jsonb_build_object('ok', false, 'reason', 'reward_text_too_long');
    end if;
    insert into public.family_goals (family_id, target_amount, current_amount, month_year, reward_suggestion)
    values (v_family, v_amount, 0, v_month, v_text)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(g) from public.family_goals g where g.id = v_row_id));

  elsif p_kind = 'family.spend_limits_set' then
    -- سقف الصرف تحكّم أبوي: أدمن عيلة العضو بس (zad_family_members_guard_update).
    if v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'admins_only');
    end if;
    if not (v_payload ? 'daily' and v_payload ? 'weekly') then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    begin
      v_daily := public.zad_round_money(p_uid, (v_payload ->> 'daily')::numeric);
      v_weekly := public.zad_round_money(p_uid, (v_payload ->> 'weekly')::numeric);
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'limit_invalid');
    end;
    if v_daily < 0 or v_weekly < 0 then
      return jsonb_build_object('ok', false, 'reason', 'limit_invalid');
    elsif v_daily > 100000000 or v_weekly > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    v_before := jsonb_build_object('daily_limit', v_target.daily_limit, 'weekly_limit', v_target.weekly_limit);
    update public.family_members set daily_limit = v_daily, weekly_limit = v_weekly where id = v_target.id;
    v_row_id := v_target.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', jsonb_build_object('id', v_target.id, 'daily_limit', v_daily, 'weekly_limit', v_weekly));

  elsif p_kind = 'family.member_profile_set' then
    -- اسم الفرد في العيلة وإيموجي الأفاتار: هو لنفسه أو أدمن العيلة (نفس سياسة family_members_update).
    -- الاسم هنا تسمية جوه العيلة بس (family_members.alias)؛ اسم الحساب (zad_users.name) مايتلمسش.
    if v_target.id is null then
      return jsonb_build_object('ok', false, 'reason', 'member_not_found');
    elsif v_target.user_id is distinct from p_uid and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    elsif not (v_payload ? 'alias' or v_payload ? 'avatar_emoji') then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    v_before := jsonb_build_object('alias', v_target.alias, 'avatar_emoji', v_target.avatar_emoji);
    v_alias_new := v_target.alias;
    v_emoji_new := v_target.avatar_emoji;
    if v_payload ? 'alias' then
      -- null أو فاضي = مسح الاسم، فالعرض يرجع لاسم الحساب.
      v_alias_new := nullif(btrim(coalesce(v_payload ->> 'alias', '')), '');
      if v_alias_new is not null and char_length(v_alias_new) > 40 then
        return jsonb_build_object('ok', false, 'reason', 'name_invalid');
      end if;
    end if;
    if v_payload ? 'avatar_emoji' then
      v_emoji_new := nullif(btrim(coalesce(v_payload ->> 'avatar_emoji', '')), '');
      if v_emoji_new is not null and char_length(v_emoji_new) > 16 then
        return jsonb_build_object('ok', false, 'reason', 'avatar_invalid');
      end if;
    end if;
    update public.family_members set alias = v_alias_new, avatar_emoji = v_emoji_new where id = v_target.id;
    v_row_id := v_target.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', jsonb_build_object('id', v_target.id, 'alias', v_alias_new, 'avatar_emoji', v_emoji_new));

  elsif p_kind = 'family.fund_added' then
    v_title := btrim(coalesce(v_payload ->> 'name', ''));
    if length(v_title) not between 1 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'name_invalid');
    end if;
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'target_amount')::numeric);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    begin
      v_event := (v_payload ->> 'event_id')::uuid;
      v_date := (v_payload ->> 'target_date')::timestamptz;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end;
    begin
      insert into public.sinking_funds (family_id, name, target_amount, event_id, target_date, created_by)
      values (v_family, v_title, v_amount, v_event, v_date, p_uid)
      returning id into v_row_id;
    exception when foreign_key_violation then
      return jsonb_build_object('ok', false, 'reason', 'event_not_found');
    end;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(f) from public.sinking_funds f where f.id = v_row_id));

  elsif p_kind = 'family.fund_contributed' then
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'amount')::numeric);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    -- زيادة على الرصيد اللي في السيرفر (مش «الرصيد اللي العميل شافه + المبلغ»): مساهمتين مع بعض ماتضيعوش.
    update public.sinking_funds set current_amount = coalesce(current_amount, 0) + v_amount where id = v_fund.id;
    v_row_id := v_fund.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_fund),
      'after', (select to_jsonb(f) from public.sinking_funds f where f.id = v_row_id));

  else
    -- family.challenge_added
    v_type := coalesce(v_payload ->> 'challenge_type', '');
    if v_type not in ('weekly', 'monthly') then
      return jsonb_build_object('ok', false, 'reason', 'challenge_type_invalid');
    end if;
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 1 and 200 then
      return jsonb_build_object('ok', false, 'reason', 'title_invalid');
    end if;
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'target_amount')::numeric);
      v_reward := public.zad_round_money(p_uid, coalesce(nullif(v_payload ->> 'reward_amount', ''), '0')::numeric);
      v_start := (v_payload ->> 'start_date')::timestamptz;
      v_end := (v_payload ->> 'end_date')::timestamptz;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_reward < 0 then
      return jsonb_build_object('ok', false, 'reason', 'negative_amount');
    elsif v_amount > 1000000000 or v_reward > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    elsif v_start is null or v_end is null or v_end <= v_start then
      return jsonb_build_object('ok', false, 'reason', 'dates_invalid');
    elsif v_reward > 0 and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'only_admins_set_rewards');
    end if;
    v_season := nullif(v_payload ->> 'season_key', '');
    v_badge := nullif(v_payload ->> 'badge', '');
    if v_season is not null and v_season !~ '^[a-z0-9_]{2,40}$' then
      return jsonb_build_object('ok', false, 'reason', 'season_invalid');
    elsif v_badge is not null and length(v_badge) not between 1 and 16 then
      return jsonb_build_object('ok', false, 'reason', 'badge_invalid');
    end if;
    insert into public.family_financial_challenges (family_id, challenge_type, title, target_amount, reward_amount,
                                                    start_date, end_date, is_active, season_key, badge)
    values (v_family, v_type, v_title, v_amount, v_reward, v_start, v_end, true, v_season, v_badge)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(c) from public.family_financial_challenges c where c.id = v_row_id));
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

revoke all on function public.zad_intent_family(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

create or replace function public.zad_budget_state_legacy(p_user uuid, p_tz text default null)
returns jsonb language plpgsql stable set search_path = public as $function$
declare
  v_user record;
  v_tz text;
  v_asof date;
  v_start date;
  v_end date;
  v_limit numeric;
  v_spent numeric;
  v_income numeric;
  v_income_allocated numeric;
  v_income_pending numeric;
  v_income_items jsonb;
  v_remaining numeric;
  v_committed numeric;
  v_obligations numeric;
  v_subscriptions numeric;
  v_next_due jsonb;
  v_items jsonb;
  v_by_category jsonb;
  v_available numeric;
  v_cash numeric;
  v_len int;
  v_elapsed int;
  v_left int;
  v_velocity numeric;
  v_daily numeric;
  v_threat text;
  v_unverified int;
begin
  select b.monthly_limit, b.limit_confirmed_at, b.cycle_start_day, b.cycle_anchor, u.currency, u.country
    into v_user
    from public.zad_users u
    left join public.zad_user_budget b on b.user_id = u.id
   where u.id = p_user;

  v_tz := coalesce(nullif(p_tz, ''), public.zad_account_timezone(p_user));
  begin
    v_asof := (now() at time zone v_tz)::date;
  exception when others then
    v_tz := 'UTC';
    v_asof := (now() at time zone 'UTC')::date;
  end;

  select cycle_start, cycle_end into v_start, v_end
  from public.zad_cycle_bounds(v_asof, v_user.cycle_start_day,
                               coalesce(v_user.cycle_anchor, 'day_of_month'), v_user.country);

  v_limit := case when coalesce(v_user.monthly_limit, 0) > 0 then v_user.monthly_limit else null end;

  -- `income` stays the honest total of money that came in — the customer is still shown
  -- what they earned. Only `income_allocated` is allowed to move the ceiling.
  select
    coalesce(sum(amount) filter (where txn_kind = 'expense'), 0),
    coalesce(sum(amount) filter (where txn_kind = 'income'), 0),
    coalesce(sum(amount) filter (where txn_kind = 'income' and counts_toward_budget is true), 0),
    coalesce(sum(amount) filter (where txn_kind = 'income' and counts_toward_budget is null), 0),
    count(*) filter (where txn_kind in ('expense','income') and coalesce(is_verified, false) = false)
  into v_spent, v_income, v_income_allocated, v_income_pending, v_unverified
  from public.zad_transactions
  where user_id = p_user
    and (created_at at time zone v_tz)::date >= v_start
    and (created_at at time zone v_tz)::date <  v_end;

  select coalesce(jsonb_agg(x order by x ->> 'created_at' desc), '[]'::jsonb) into v_income_items
  from (
    select jsonb_build_object(
      'id', id, 'title', title, 'amount', round(amount::numeric, public.zad_money_decimals(v_user.currency)),
      'created_at', created_at) as x
    from public.zad_transactions
    where user_id = p_user and txn_kind = 'income' and counts_toward_budget is null
      and (created_at at time zone v_tz)::date >= v_start
      and (created_at at time zone v_tz)::date <  v_end
    order by created_at desc
    limit 10
  ) i;

  v_remaining := case when v_limit is null then null else v_limit - v_spent + v_income_allocated end;

  select coalesce(sum(amount), 0) into v_obligations
  from public.zad_obligations
  where user_id = p_user and active and confirmed
    and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
    and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end;

  select coalesce(sum(amount), 0) into v_subscriptions
  from public.zad_subscriptions
  where user_id = p_user and is_active
    and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) is not null
    and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) <= v_end;

  v_committed := v_obligations + v_subscriptions;
  v_available := case when v_remaining is null then null else v_remaining - v_committed end;

  select coalesce(jsonb_agg(x order by x->>'next_due'), '[]'::jsonb) into v_items from (
    select jsonb_build_object(
      'title', title, 'amount', round(amount::numeric, public.zad_money_decimals(v_user.currency)), 'kind', kind,
      'next_due', public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof)) as x
    from public.zad_obligations
    where user_id = p_user and active and confirmed
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) is not null
      and public.zad_obligation_next_due(recurrence, due_day, due_date, v_asof) <= v_end
    union all
    select jsonb_build_object(
      'title', title, 'amount', round(amount::numeric, public.zad_money_decimals(v_user.currency)), 'kind', 'subscription',
      'next_due', public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof)) as x
    from public.zad_subscriptions
    where user_id = p_user and is_active
      and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) is not null
      and public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_asof) <= v_end
  ) s;

  v_next_due := v_items -> 0;

  select coalesce(jsonb_object_agg(cat, amt), '{}'::jsonb) into v_by_category from (
    select coalesce(nullif(category, ''), 'أخرى') as cat, round(sum(amount)::numeric, public.zad_money_decimals(v_user.currency)) as amt
    from public.zad_transactions
    where user_id = p_user and txn_kind = 'expense'
      and (created_at at time zone v_tz)::date >= v_start
      and (created_at at time zone v_tz)::date <  v_end
    group by 1
  ) c;

  v_cash := public.zad_cash_balance(p_user);

  v_len := greatest((v_end - v_start), 1);
  v_elapsed := greatest((v_asof - v_start) + 1, 1);
  v_left := greatest((v_end - v_asof), 0);

  v_velocity := case
    when v_limit is null then null
    when v_limit * v_elapsed / v_len <= 0 then 0
    else v_spent / (v_limit * v_elapsed / v_len)
  end;

  v_daily := case
    when v_remaining is null then null
    when v_left > 0 then v_remaining / v_left
    else v_remaining
  end;

  v_threat := case
    when v_remaining is null then 'UNKNOWN'
    when v_remaining < 0 then 'OVER'
    when v_velocity > 1.3 then 'DANGER'
    when v_velocity > 1.05 then 'WATCH'
    else 'SAFE'
  end;

  return jsonb_build_object(
    'user_id', p_user,
    'timezone', v_tz,
    'as_of', v_asof,
    'currency', v_user.currency,
    'country', v_user.country,
    'cycle_start', v_start,
    'cycle_end', v_end,
    'cycle_length_days', v_len,
    'days_elapsed', v_elapsed,
    'days_left', v_left,
    'monthly_limit', round(v_limit, public.zad_money_decimals(v_user.currency)),
    'limit_confirmed', v_user.limit_confirmed_at is not null,
    'spent', round(v_spent, public.zad_money_decimals(v_user.currency)),
    'income', round(v_income, public.zad_money_decimals(v_user.currency)),
    'income_allocated', round(v_income_allocated, public.zad_money_decimals(v_user.currency)),
    'income_pending', round(v_income_pending, public.zad_money_decimals(v_user.currency)),
    'income_awaiting_decision', v_income_items,
    'remaining', round(v_remaining, public.zad_money_decimals(v_user.currency)),
    'committed', round(v_committed, public.zad_money_decimals(v_user.currency)),
    'committed_obligations', round(v_obligations, public.zad_money_decimals(v_user.currency)),
    'committed_subscriptions', round(v_subscriptions, public.zad_money_decimals(v_user.currency)),
    'committed_items', v_items,
    'next_obligation_due', v_next_due,
    'by_category', v_by_category,
    'available', round(v_available, public.zad_money_decimals(v_user.currency)),
    'cash_on_hand', round(v_cash, public.zad_money_decimals(v_user.currency)),
    'daily_allowance_left', round(v_daily, public.zad_money_decimals(v_user.currency)),
    'velocity', round(v_velocity, 4),
    'threat', v_threat,
    'unverified_count', v_unverified,
    'computed_at', now()
  );
end;
$function$;
