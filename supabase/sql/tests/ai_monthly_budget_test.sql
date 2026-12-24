\set ON_ERROR_STOP on

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'mona@gmail.com'),
  ('00000000-0000-0000-0000-000000000002', 'sara@gmail.com'),
  ('00000000-0000-0000-0000-000000000003', 'omar@hotmail.com'),
  ('00000000-0000-0000-0000-000000000004', 'smoke+1@example.invalid'),
  ('00000000-0000-0000-0000-000000000005', 'qa@zad-app-test.dev'),
  ('00000000-0000-0000-0000-000000000006', null),
  ('00000000-0000-0000-0000-000000000007', 'x@Example.COM'),
  ('00000000-0000-0000-0000-000000000008', 'y@myexample.com'),
  ('00000000-0000-0000-0000-000000000009', 'acceptance-probe@zad.invalid');
insert into public.family_members (family_id, user_id) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000002');

create function pg_temp.take(p_bucket text, p_cost numeric, p_user int default null, p_house numeric default null)
returns jsonb language sql as $$
  select public.zad_google_budget_take(p_bucket, p_cost, null, 9,
    case when p_user is null then null else ('00000000-0000-0000-0000-' || lpad(p_user::text, 12, '0'))::uuid end, p_house);
$$;

do $$
declare r jsonb; s jsonb; last_month date := (date_trunc('month', now() at time zone 'utc') - interval '1 month')::date;
begin
  -- the migration kept this month's spend and set the new split
  s := public.zad_google_budget_status();
  assert (s #>> '{buckets,google_tts_paid,spent_usd}')::numeric = 0.40, 'existing spend kept';
  assert (s #>> '{buckets,google_llm_emergency,cap_usd}')::numeric = 3.50, 'chat cap';
  assert (s #>> '{buckets,google_maps_paid,cap_usd}')::numeric = 3.00, 'maps cap';
  assert (s #>> '{buckets,google_pharmacy_paid,cap_usd}')::numeric = 1.00, 'pharmacy cap';
  assert (s #>> '{buckets,google_tts_paid,cap_usd}')::numeric = 1.50, 'voice cap';
  assert (select sum(cap_usd) from public.zad_google_budget) = 9, 'caps sum to 9';

  -- test accounts
  assert public.zad_is_test_account('00000000-0000-0000-0000-000000000004');
  assert public.zad_is_test_account('00000000-0000-0000-0000-000000000005');
  assert public.zad_is_test_account('00000000-0000-0000-0000-000000000007');
  assert public.zad_is_test_account('00000000-0000-0000-0000-000000000009');
  assert not public.zad_is_test_account('00000000-0000-0000-0000-000000000001');
  assert not public.zad_is_test_account('00000000-0000-0000-0000-000000000006');
  assert not public.zad_is_test_account('00000000-0000-0000-0000-000000000008');
  assert not public.zad_is_test_account(gen_random_uuid());
  r := pg_temp.take('google_llm_emergency', 0.10, 4);
  assert r->>'reason' = 'test_account' and not (r->>'allowed')::boolean, 'test account denied';
  r := pg_temp.take('google_maps_paid', 0.032, 9);
  assert r->>'reason' = 'test_account', 'test account denied on maps too';
  assert (public.zad_google_budget_status()->>'total_spent_usd')::numeric = 0.40, 'test account spent nothing';

  -- household cap: two members share one, default 0.75
  assert (pg_temp.take('google_llm_emergency', 0.50, 1)->>'allowed')::boolean;
  assert (pg_temp.take('google_llm_emergency', 0.25, 2)->>'allowed')::boolean, 'exactly the cap';
  r := pg_temp.take('google_llm_emergency', 0.01, 2);
  assert r->>'reason' = 'household_cap_exhausted', 'family shares the cap';
  assert (pg_temp.take('google_llm_emergency', 0.01, 3)->>'allowed')::boolean, 'no family = own cap';
  assert (pg_temp.take('google_llm_emergency', 0.01, 1, 2.0)->>'allowed')::boolean, 'cap from the secret';
  assert (pg_temp.take('google_maps_paid', 0.01, 1)->>'allowed')::boolean, 'household cap is chat only';
  assert (public.zad_google_budget_status() #>> '{buckets,google_llm_emergency,spent_usd}')::numeric = 0.77,
    'a household refusal costs the bucket nothing';

  -- bucket and global caps
  assert pg_temp.take('google_llm_emergency', 2.74)->>'reason' = 'bucket_cap_exhausted';
  assert (pg_temp.take('google_llm_emergency', 2.73)->>'allowed')::boolean;
  assert pg_temp.take('google_pharmacy_paid', 1.01)->>'reason' = 'bucket_cap_exhausted';
  assert pg_temp.take('google_tts_paid', 1.11)->>'reason' = 'bucket_cap_exhausted';
  update public.zad_google_budget set cap_usd = 9 where bucket = 'google_maps_paid';
  assert pg_temp.take('google_maps_paid', 5.10)->>'reason' = 'global_cap_exhausted';
  update public.zad_google_budget set cap_usd = 3 where bucket = 'google_maps_paid';
  assert pg_temp.take('nope', 0.01)->>'reason' = 'unknown_bucket';
  assert pg_temp.take('google_maps_paid', 0)->>'reason' = 'invalid_request';

  -- month rollover
  update public.zad_google_budget set period_start = last_month;
  update public.zad_google_household_spend set period_start = last_month;
  s := public.zad_google_budget_status();
  assert (s->>'total_spent_usd')::numeric = 0, 'last month is not shown as this month';
  assert (s->>'period_start')::date = date_trunc('month', now() at time zone 'utc')::date;
  r := pg_temp.take('google_llm_emergency', 0.10, 1);
  assert (r->>'allowed')::boolean and (r->>'total_spent_usd')::numeric = 0.10, 'new month starts at zero';
  assert (select count(*) from public.zad_google_budget_history where period_start = last_month) = 4, 'archived';
  assert (select spent_usd from public.zad_google_budget_history
           where bucket = 'google_llm_emergency' and period_start = last_month) = 3.50, 'archived spend';
  assert (select count(*) from public.zad_google_budget where period_start = last_month) = 0;
  assert (select sum(calls_count) from public.zad_google_budget) = 1;
  assert (select count(*) from public.zad_google_household_spend) = 1, 'old household rows gone';

  -- service role only
  assert not has_function_privilege('authenticated',
    'public.zad_google_budget_take(text,numeric,numeric,numeric,uuid,numeric)', 'execute');
  assert not has_function_privilege('anon', 'public.zad_is_test_account(uuid)', 'execute');
  assert not has_table_privilege('authenticated', 'public.zad_google_household_spend', 'select');
  assert to_regprocedure('public.zad_google_budget_take(text,numeric,numeric,numeric)') is null;
  raise notice 'ai_monthly_budget: ok';
end $$;
