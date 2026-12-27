-- After 20261234160000: one child, and the parent's page, the weekly report and the child's own figure agree.
\set ON_ERROR_STOP on
begin;
do $$
declare
  dad uuid := gen_random_uuid(); kid uuid := gen_random_uuid(); stranger uuid := gen_random_uuid();
  fam uuid := gen_random_uuid(); own numeric; page numeric; week numeric; n int;
begin
  insert into auth.users (id) values (dad), (kid), (stranger) on conflict do nothing;
  insert into public.zad_users (id, country, currency) values
    (dad, 'EG', 'EGP'), (kid, 'EG', 'EGP'), (stranger, 'EG', 'EGP') on conflict (id) do update set country = 'EG', currency = 'EGP';
  -- Pay day 8 days ago, so the cycle and the week below both hold every row.
  insert into public.zad_user_budget (user_id, monthly_limit, limit_confirmed_at, cycle_start_day)
    values (kid, 500, now(), extract(day from (now() at time zone 'Africa/Cairo')::date - 8)::int)
  on conflict (user_id) do update set monthly_limit = 500, cycle_start_day = excluded.cycle_start_day, balance_anchored_at = null;
  insert into public.family_groups (id) values (fam);
  insert into public.family_members (family_id, user_id, role) values (fam, dad, 'admin'), (fam, kid, 'child');
  -- 150 really spent; 200 withdrawn as cash (is_expense, but a transfer); 100 of allowance received.
  insert into public.zad_transactions (user_id, title, amount, is_expense, txn_kind, category, created_at) values
    (kid, 'حلويات', 150, true, 'expense', 'أكل', now() - interval '2 days'),
    (kid, 'سحب', 200, true, 'transfer', 'تحويل', now() - interval '1 day'),
    (kid, 'مصروف', 100, false, 'income', 'دخل', now() - interval '1 day');

  own := (public.zad_budget_state(kid) ->> 'cycle_spent')::numeric;
  select sum(amount) into week from public.zad_real_expenses(kid, now() - interval '7 days');
  perform set_config('request.jwt.claims', json_build_object('sub', dad)::text, true);
  select spent into page from public.zad_family_children_spent(fam) where user_id = kid and monthly_limit = 500;
  assert own = 150, 'the child''s own figure: ' || coalesce(own::text, 'none');
  assert page = own, 'the parent''s page: ' || coalesce(page::text, 'none');
  assert week = own, 'the weekly report: ' || coalesce(week::text, 'none');

  perform set_config('request.jwt.claims', json_build_object('sub', kid)::text, true);
  select count(*) into n from public.zad_family_children_spent(fam);
  assert n = 0, 'a child is not a parent';
  perform set_config('request.jwt.claims', json_build_object('sub', stranger)::text, true);
  select count(*) into n from public.zad_family_children_spent(fam);
  assert n = 0, 'a stranger sees nothing';
  assert not has_function_privilege('authenticated', 'public.zad_real_expenses(uuid, timestamptz)', 'execute'),
    'the rows are for the server only';
end $$;
rollback;
\echo one_child_spent_figure: all checks passed
