-- After 20261234130000: pay day 8 days ago, whatever day the balance was set on.
\set ON_ERROR_STOP on
begin;
do $$
declare
  old_balance uuid := gen_random_uuid(); fast uuid := gen_random_uuid(); fresh uuid := gen_random_uuid();
  s jsonb; t text;
begin
  insert into auth.users (id) values (old_balance), (fast), (fresh) on conflict do nothing;
  insert into public.zad_users (id, country, currency) values
    (old_balance, 'EG', 'EGP'), (fast, 'EG', 'EGP'), (fresh, 'EG', 'EGP') on conflict (id) do update set country = 'EG', currency = 'EGP';
  insert into public.zad_user_budget (user_id, monthly_limit, limit_confirmed_at, balance_anchored_at, cycle_start_day)
  select u, l, now(), now() - d, extract(day from (now() at time zone 'Africa/Cairo')::date - 8)::int
    from (values (old_balance, 5000, interval '38 days'), (fast, 5000, interval '38 days'), (fresh, 900, interval '1 day')) v(u, l, d)
  on conflict (user_id) do update set monthly_limit = excluded.monthly_limit, limit_confirmed_at = excluded.limit_confirmed_at,
    balance_anchored_at = excluded.balance_anchored_at, cycle_start_day = excluded.cycle_start_day;
  insert into public.zad_transactions (user_id, title, amount, is_expense, txn_kind, category, created_at) values
    (old_balance, 'بقالة', 5000, true, 'expense', 'البقالة', now() - interval '20 days'),
    (old_balance, 'مرتب', 5000, false, 'income', 'دخل', now() - interval '7 days'),
    (old_balance, 'بقالة', 1000, true, 'expense', 'البقالة', now() - interval '2 days'),
    (fast, 'بقالة', 5000, true, 'expense', 'البقالة', now() - interval '20 days'),
    (fast, 'مرتب', 5000, false, 'income', 'دخل', now() - interval '7 days'),
    (fast, 'بقالة', 3000, true, 'expense', 'البقالة', now() - interval '2 days'),
    (fresh, 'بقالة', 4000, true, 'expense', 'البقالة', now() - interval '3 days'),
    (fresh, 'بقالة', 100, true, 'expense', 'البقالة', now() - interval '1 hour');

  s := public.zad_budget_state(old_balance);
  assert (s ->> 'cycle_spent')::numeric = 1000, 'spent since pay day: ' || s::text;
  assert (s ->> 'cycle_income')::numeric = 5000, 'income since pay day';
  assert (s -> 'cycle_by_category' ->> 'البقالة')::numeric = 1000, 'categories since pay day';
  assert (s ->> 'spent')::numeric = 6000, 'the old field keeps its meaning for app 1.4.0';
  assert (s ->> 'available')::numeric = 4000, 'available does not move';

  perform public._agent_spending_ahead_for_user(old_balance);
  assert not exists (select 1 from public.agent_tasks where user_id = old_balance and kind = 'spending_ahead'),
    '1,000 of 5,000 after nine days is no reason to worry anyone';

  perform public._agent_spending_ahead_for_user(fast);
  select task_description into t from public.agent_tasks where user_id = fast and kind = 'spending_ahead';
  assert t like '%صرفت 3000.00 من 5000.00%', 'the alert says the cycle''s own figures: ' || coalesce(t, 'none');

  -- A balance set yesterday (900 left): the cycle's 4,100 is weighed against the 4,900 it had, not against 900.
  s := public.zad_budget_state(fresh);
  assert (s ->> 'cycle_spent')::numeric = 4100 and (s ->> 'available')::numeric = 800, 'fresh balance: ' || s::text;
  perform public._agent_spending_ahead_for_user(fresh);
  select task_description into t from public.agent_tasks where user_id = fresh and kind = 'spending_ahead';
  assert t like '%صرفت 4100.00 من 4900.00%', 'spent and money of the same cycle: ' || coalesce(t, 'none');
end $$;
rollback;
\echo one_spent_figure: all checks passed
