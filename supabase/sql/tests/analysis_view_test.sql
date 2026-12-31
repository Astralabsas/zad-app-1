-- zad_view_analysis (20261234230000): every number comes from the same day rows, each finding stands on enough evidence, and
-- nobody else's rows are in it. Dates are built from today in the account's zone, so it runs on any day.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
-- at(5, '21:00'): five days ago at nine in the evening in Cairo.
create or replace function pg_temp.at(p_ago int, p_time time default '12:00') returns timestamptz language sql stable as $$
  select ((now() at time zone 'Africa/Cairo')::date - p_ago + p_time) at time zone 'Africa/Cairo' $$;
create or replace function pg_temp.day(p_ago int) returns text language sql stable as $$ select ((now() at time zone 'Africa/Cairo')::date - p_ago)::text $$;
create or replace function pg_temp.fact(p jsonb, p_id text) returns jsonb language sql immutable as $$ select f from jsonb_array_elements(p -> 'findings') f where f ->> 'id' = p_id $$;

do $$
declare
  a uuid := '00000000-0000-0000-0000-0000000000a1';  -- the home with a history
  b uuid := '00000000-0000-0000-0000-0000000000b2';  -- the same family, another account
  c uuid := '00000000-0000-0000-0000-0000000000c3';  -- nothing yet
  k uuid := '00000000-0000-0000-0000-0000000000d4';  -- a child
  o uuid := '00000000-0000-0000-0000-0000000000e5';  -- one dear day, no pattern
  w uuid := '00000000-0000-0000-0000-0000000000f6';  -- paid twenty days ago
  m uuid := '00000000-0000-0000-0000-0000000000a7';  -- three-decimal currency, text price, stopped category
  fam uuid := '00000000-0000-0000-0000-0000000000f1';
  i int;
begin
  insert into auth.users values (a), (b), (c), (k), (o), (w), (m);
  insert into public.zad_users (id, currency, timezone) values (a, 'EGP', 'Africa/Cairo'), (b, 'EGP', 'Africa/Cairo'), (c, 'EGP', 'Africa/Cairo'), (k, 'EGP', 'Africa/Cairo'), (o, 'EGP', 'Africa/Cairo'), (m, 'KWD', 'Africa/Cairo');
  insert into public.zad_users (id, currency, timezone, test_cycle_start) values (w, 'EGP', 'Africa/Cairo', pg_temp.day(20)::date);
  insert into public.family_groups (id) values (fam);
  insert into public.family_members (family_id, user_id, role) values (fam, a, 'admin'), (fam, b, 'member'), (fam, k, 'child');

  insert into public.zad_transactions (user_id, amount, title, category, txn_kind, created_at) values (a, 9000, 'راتب', 'دخل', 'income', pg_temp.at(100));
  -- One weekday costs 300 every week; the other days 60 now and then.
  foreach i in array array[2, 9, 16, 23, 30, 37, 44, 51] loop
    insert into public.zad_transactions (user_id, amount, title, category, created_at) values (a, 300, 'مطعم الركن', 'المطاعم', pg_temp.at(i, '21:00'));
  end loop;
  foreach i in array array[1, 4, 6, 11, 13, 18, 25, 27, 33, 35, 40, 42, 47, 49, 54] loop
    insert into public.zad_transactions (user_id, amount, title, category, created_at) values (a, 60, 'سوق الندى', 'البقالة', pg_temp.at(i, '10:00'));
  end loop;
  insert into public.zad_transactions (user_id, amount, title, merchant_name, category, created_at) values
    (a, 60, 'سوق الندى', 'com.some.bank', 'البقالة', pg_temp.at(20, '00:30')),  -- still the evening before in UTC
    (a, 400, 'كهربا', null, 'الفواتير', pg_temp.at(5, '13:00')), (a, 100, 'كهربا', null, 'الفواتير', pg_temp.at(45, '13:00'));
  insert into public.zad_transactions (user_id, amount, title, category, txn_kind, counts_toward_budget, created_at) values
    (a, 5000, 'تحويل', 'تحويلات', 'transfer', true, pg_temp.at(1)), (a, 777, 'شغل', 'أخرى', 'expense', false, pg_temp.at(1));

  insert into public.zad_purchases (user_id, source_type, lines, created_at) values
    (a, 'receipt', '[{"name":"لبن 1 لتر","unit":"قطعة","category":"الألبان","quantity":2,"price":92},{"name":"طماطم","unit":"قطعة","category":"الخضار","quantity":1,"price":18}]', pg_temp.at(1)),
    (a, 'receipt', '[{"name":"عيش"},{"name":"بيض"},{"name":"جبنة","unit":"جرام","category":"الألبان","quantity":250,"price":28}]', pg_temp.at(4)),
    (a, 'telegram', '[{"name":"موز"}]', pg_temp.at(6)), (a, 'chat', '[{"name":"سكر"},{"name":"شاي"}]', pg_temp.at(11)),
    (a, 'receipt', '[{"name":"لبن  1 لتر","unit":"قطعة","category":"الألبان","quantity":2,"price":80},{"name":"طماطم","unit":"قطعة","category":"الخضار","quantity":1,"price":10},
                     {"name":"جبنة","unit":"جم","category":"الألبان","quantity":500,"price":50},{"name":"أ"},{"name":"ب"},{"name":"ج"},{"name":"د"},{"name":"هـ"}]', pg_temp.at(13)),
    (a, 'pharmacy', '[{"name":"دوا"}]', pg_temp.at(3)), (a, 'receipt', '[]', pg_temp.at(3));

  insert into public.zad_appointments (user_id, title, starts_at, status) values
    (a, 'دكتور', pg_temp.at(2), 'done'), (a, 'كشف', pg_temp.at(9), 'done'), (a, 'أشعة', pg_temp.at(16), 'done'), (a, 'ملغي', pg_temp.at(1), 'cancelled');
  insert into public.zad_pharmacy_items (user_id, name, dose_times) values (a, 'دوا الضغط', '["09:00","21:00"]');
  for i in 1..14 loop
    insert into public.zad_pharmacy_doses (user_id, status, scheduled_at) values (a, 'taken', pg_temp.at(i, '09:00')),
      (a, case when i in (1, 2, 4, 6, 9, 11, 13) then 'missed' else 'taken' end, pg_temp.at(i, '21:00'));
  end loop;
  insert into public.zad_waste_log (user_id, item_name, logged_at) values (a, 'خيار', pg_temp.at(7)), (a, 'خيار', pg_temp.at(8)), (a, 'زبادي', pg_temp.at(8)), (b, 'لحمة', pg_temp.at(8));
  insert into public.family_chores (family_id, title, is_completed, completed_at) values (fam, 'الزبالة', true, pg_temp.at(3)), (fam, 'الغسيل', true, pg_temp.at(3)), (fam, 'المواعين', false, null);
  insert into public.agent_actions (user_id, tool_name, target_table, target_id, status, result_summary, created_at) values
    (a, 'add_appointment', 'zad_appointments', gen_random_uuid(), 'applied', 'ضفت ميعاد', pg_temp.at(1)), (a, 'remember', null, null, 'applied', 'حفظت معلومة', pg_temp.at(1)),
    (a, 'app_command', null, null, 'applied', 'فتحت شاشة', pg_temp.at(1)), (a, 'log_transaction', 'zad_transactions', gen_random_uuid(), 'undone', 'سجلت', pg_temp.at(1));

  insert into public.zad_transactions (user_id, amount, title, category, created_at) values (b, 9999, 'سر', 'البقالة', pg_temp.at(1));
  insert into public.zad_pharmacy_doses (user_id, status, scheduled_at) values (b, 'missed', pg_temp.at(1));
  insert into public.agent_actions (user_id, tool_name, target_table, target_id, created_at) values (b, 'log_transaction', 'zad_transactions', gen_random_uuid(), pg_temp.at(1));

  -- One weekday has a 2000 and two small ones; every other weekday has two of 50.
  insert into public.zad_transactions (user_id, amount, title, category, created_at) values (o, 1, 'x', 'أخرى', pg_temp.at(50)),
    (o, 2000, 'تلاجة', 'أخرى', pg_temp.at(10)), (o, 20, 'x', 'أخرى', pg_temp.at(17)), (o, 20, 'x', 'أخرى', pg_temp.at(24));
  foreach i in array array[1, 2, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14] loop insert into public.zad_transactions (user_id, amount, title, category, created_at) values (o, 50, 'x', 'أخرى', pg_temp.at(i)); end loop;

  foreach i in array array[20, 19, 18, 17] loop insert into public.zad_transactions (user_id, amount, title, category, created_at) values (w, 100, 'x' || i, 'البقالة', pg_temp.at(i)); end loop;
  insert into public.zad_transactions (user_id, amount, title, category, created_at) values (w, 400, 'y', 'البقالة', pg_temp.at(16)),
    (w, 30, 'z1', 'البقالة', pg_temp.at(10)), (w, 30, 'z2', 'البقالة', pg_temp.at(6)), (w, 30, 'z3', 'البقالة', pg_temp.at(2));

  insert into public.zad_transactions (user_id, amount, title, category, created_at) values
    (m, 0.125, 'سوق', 'البقالة', pg_temp.at(1)), (m, 0.125, 'سوق', 'البقالة', pg_temp.at(2)), (m, 0.125, 'مقهى', 'المطاعم', pg_temp.at(3)),
    (m, 0.125, 'سوق', 'البقالة', pg_temp.at(55)), (m, 0.125, 'سوق', 'البقالة', pg_temp.at(50)), (m, 0.375, 'كهربا', 'الفواتير', pg_temp.at(40));
  insert into public.zad_purchases (user_id, source_type, lines, created_at) values
    (m, 'receipt', '[{"name":"زيت","unit":"علبة","category":"البقالة","quantity":1,"price":2.5},{"name":"ملح","unit":"علبة","category":"البقالة","quantity":1,"price":"bad"}]', pg_temp.at(10)),
    (m, 'receipt', '[{"name":"زيت","unit":"علبة","category":"البقالة","quantity":2,"price":6.0}]', pg_temp.at(2));
end $$;

select pg_temp.who('00000000-0000-0000-0000-0000000000a1');
do $$
declare
  r jsonb := public.zad_view_analysis(30);
  w jsonb := public.zad_view_analysis(7);
  q jsonb := public.zad_view_analysis(90);
  f jsonb;
  one jsonb;
begin
  perform pg_temp.check(r ->> 'ok' = 'true' and r ->> 'view' = 'analysis' and r -> 'period' ->> 'currency' = 'EGP', 'the view answers');
  perform pg_temp.check(jsonb_array_length(r -> 'points') = 30 and r -> 'points' -> 0 ->> 'd' = pg_temp.day(29) and r -> 'points' -> 29 ->> 'd' = pg_temp.day(0), 'thirty days, oldest first, to today');
  perform pg_temp.check((r -> 'totals' ->> 'spent')::numeric = 2140, 'expenses only: no transfer, nothing off the budget, nobody else');
  perform pg_temp.check((select sum((d ->> 'spent')::numeric) from jsonb_array_elements(r -> 'points') d) = 2140, 'the days add up to the total');
  perform pg_temp.check((select sum((d ->> 'amount')::numeric) from jsonb_array_elements(r -> 'categories') d) = 2140, 'the categories add up to the total');
  perform pg_temp.check((select sum((d ->> 'amount')::numeric) from jsonb_array_elements(r -> 'heat' -> 'cells') d) = 3860, 'the hours cover eight weeks');
  perform pg_temp.check((r -> 'totals' ->> 'change_pct')::int = 24 and (r -> 'totals' -> 'prev' ->> 'spent')::numeric = 1720, 'against the thirty days before');
  perform pg_temp.check((r -> 'totals' ->> 'avg_day')::numeric = 71.33 and r -> 'totals' -> 'top_day' ->> 'd' = pg_temp.day(5), 'the average day and the dearest one');

  select d into one from jsonb_array_elements(r -> 'points') d where d ->> 'd' = pg_temp.day(20);
  perform pg_temp.check((one ->> 'spent')::numeric = 60 and one -> 'top' -> 0 ->> 't' = 'سوق الندى', 'half past midnight in Cairo is that day, and a bank package is not a shop');
  select d into one from jsonb_array_elements(r -> 'points') d where d ->> 'd' = pg_temp.day(1);
  perform pg_temp.check((one ->> 'items')::int = 2 and (one ->> 'trips')::int = 1 and (one ->> 'due')::int = 2 and (one ->> 'taken')::int = 1 and one -> 'visits' = '[]'::jsonb, 'one day holds the home and the health, not a cancelled appointment');
  perform pg_temp.check((one ->> 'zad')::int = 2 and one ->> 'zad_said' = 'حفظت معلومة', 'what Zad did that day, not what was undone or only opened');
  select d into one from jsonb_array_elements(r -> 'points') d where d ->> 'd' = pg_temp.day(3);
  perform pg_temp.check((one ->> 'items')::int = 0 and (one ->> 'tasks')::int = 2, 'a pharmacy receipt is not the home''s shopping; the family''s tasks count');
  perform pg_temp.check((r -> 'totals' ->> 'due')::int = 28 and (r -> 'totals' ->> 'taken')::int = 21 and (r -> 'totals' ->> 'dose_pct')::int = 75, 'only my doses');

  f := pg_temp.fact(r, 'peak_weekday');
  perform pg_temp.check((f -> 'facts' ->> 'avg')::int = 300 and (f -> 'facts' ->> 'dow')::int = extract(isodow from pg_temp.day(2)::date), 'the weekday that costs more');
  perform pg_temp.check(f -> 'days' = to_jsonb(array[pg_temp.day(23), pg_temp.day(16), pg_temp.day(9), pg_temp.day(2)]), 'with its own days');
  perform pg_temp.check(f -> 'facts' -> 'since' = r -> 'heat' -> 'from', 'and the day its average starts from');
  perform pg_temp.check(pg_temp.fact(w, 'peak_weekday') is null, 'one week does not show a weekly habit');
  f := pg_temp.fact(r, 'dear_day');
  perform pg_temp.check(f -> 'facts' ->> 'date' = pg_temp.day(5) and (f -> 'facts' ->> 'share_pct')::int = 19 and f -> 'facts' ->> 'top' = 'كهربا', 'the dearest day, its share and what it was');
  f := pg_temp.fact(r, 'category_moved');
  perform pg_temp.check(f -> 'facts' ->> 'category' = 'الفواتير' and (f -> 'facts' ->> 'now')::numeric = 400 and (f -> 'facts' ->> 'change_pct')::int = 300, 'the category that moved most');
  perform pg_temp.check(pg_temp.fact(w, 'category_moved') is null, 'a monthly bill is not news in a week');
  f := pg_temp.fact(r, 'top_place');
  perform pg_temp.check(f -> 'facts' = '{"place": "سوق الندى", "times": 9, "amount": 540, "avg": 60}'::jsonb and jsonb_array_length(f -> 'days') = 9, 'where the home keeps going back');
  f := pg_temp.fact(r, 'price_rise');
  perform pg_temp.check((f -> 'facts' ->> 'was')::numeric = 40 and (f -> 'facts' ->> 'now')::numeric = 46 and (f -> 'facts' ->> 'change_pct')::int = 15, 'one unit against one unit, and never a vegetable by the piece');
  f := pg_temp.fact(r, 'small_trips');
  perform pg_temp.check((f -> 'facts' ->> 'trips')::int = 5 and (f -> 'facts' ->> 'small')::int = 4 and (f -> 'facts' ->> 'items')::int = 16, 'many trips for a few items');
  f := pg_temp.fact(r, 'visits_cost');
  perform pg_temp.check((f -> 'facts' ->> 'with')::int = 300 and (f -> 'facts' ->> 'visit_days')::int = 3, 'days with an appointment');
  f := pg_temp.fact(r, 'busy_doses');
  perform pg_temp.check((f -> 'facts' ->> 'busy_pct')::int = 50 and (f -> 'facts' ->> 'calm_pct')::int = 100, 'doses on days out against days at home');
  f := pg_temp.fact(r, 'waste');
  perform pg_temp.check((f -> 'facts' ->> 'n')::int = 3 and f -> 'facts' -> 'items' = '["خيار", "زبادي"]'::jsonb, 'what was thrown away, mine only');
  perform pg_temp.check((select bool_and((x.f ->> 'strength')::numeric <= lagged) from (select e.f, lag((e.f ->> 'strength')::numeric, 1, 1) over (order by e.i) as lagged from jsonb_array_elements(r -> 'findings') with ordinality e(f, i)) x), 'the strongest finding first');
  perform pg_temp.check(r -> 'locked' = '[]'::jsonb, 'nothing is asked for that is already there');

  perform pg_temp.check(jsonb_array_length(w -> 'points') = 7 and (w -> 'totals' ->> 'spent')::numeric = 880 and (w -> 'totals' ->> 'change_pct')::int = 110, 'a week against the week before');
  perform pg_temp.check(q -> 'totals' ->> 'change_pct' is null and jsonb_typeof(q -> 'totals' -> 'prev') = 'null', 'no comparison with a time before the first record');
  perform pg_temp.check(jsonb_array_length(q -> 'points') = 13 and q -> 'points' -> 12 ->> 'to' = pg_temp.day(0) and q -> 'points' -> 12 ->> 'd' = pg_temp.day(6), 'three months are thirteen weeks, to today');
  perform pg_temp.check((select sum((d ->> 'spent')::numeric) from jsonb_array_elements(q -> 'points') d) = 3860 and (q -> 'totals' ->> 'spent')::numeric = 3860, 'the weeks add up too');
  perform pg_temp.check(q -> 'points' -> 12 -> 'top' -> 0 = '{"t": "كهربا", "a": 400}'::jsonb and q -> 'points' -> 12 -> 'visits' = '["دكتور"]'::jsonb and (q -> 'points' -> 12 ->> 'zad')::int = 2, 'a week names its largest and its appointments');
  perform pg_temp.check((public.zad_view_analysis(5) -> 'period' ->> 'days')::int = 7 and (public.zad_view_analysis(400) -> 'period' ->> 'days')::int = 91 and (public.zad_view_analysis(null) -> 'period' ->> 'days')::int = 30, 'only the three periods');
end $$;

select pg_temp.who('00000000-0000-0000-0000-0000000000c3');
do $$
declare r jsonb := public.zad_view_analysis();
begin
  perform pg_temp.check(r ->> 'ok' = 'true' and jsonb_array_length(r -> 'points') = 30 and (r -> 'totals' ->> 'spent')::numeric = 0 and r -> 'categories' = '[]'::jsonb and r -> 'heat' -> 'cells' = '[]'::jsonb, 'a new account opens');
  perform pg_temp.check(r -> 'findings' = '[]'::jsonb and r -> 'totals' ->> 'change_pct' is null, 'and claims nothing');
  perform pg_temp.check((select array_agg(l ->> 'id' order by l ->> 'id') from jsonb_array_elements(r -> 'locked') l) = array['expenses', 'receipts'], 'and asks for money and receipts only, not for doses it has no medicine for');
end $$;

select pg_temp.who('00000000-0000-0000-0000-0000000000e5');
do $$
declare r jsonb := public.zad_view_analysis(30);
begin
  perform pg_temp.check(pg_temp.fact(r, 'peak_weekday') is null, 'one dear day is not a weekly habit');
  perform pg_temp.check(pg_temp.fact(r, 'dear_day') -> 'facts' ->> 'date' = pg_temp.day(10), 'it is a dear day');
  perform pg_temp.check((select l from jsonb_array_elements(r -> 'locked') l where l ->> 'id' = 'labels') = '{"id": "labels", "have": 0, "need": 15}'::jsonb, 'expenses with no category are worth a word');
end $$;

select pg_temp.who('00000000-0000-0000-0000-0000000000f6');
do $$
declare f jsonb := pg_temp.fact(public.zad_view_analysis(30), 'payday_week');
begin
  perform pg_temp.check(f -> 'facts' ->> 'start' = pg_temp.day(20) and (f -> 'facts' ->> 'avg')::int = 67 and (f -> 'facts' ->> 'later_avg')::int = 5 and jsonb_array_length(f -> 'days') = 5, 'the week after pay day against the rest');
  perform pg_temp.check(pg_temp.fact(public.zad_view_analysis(7), 'payday_week') is null, 'nor the week after pay day, which is no longer in it');
end $$;
reset role;
update public.zad_users set test_cycle_start = pg_temp.day(12)::date where id = '00000000-0000-0000-0000-0000000000f6';
insert into public.zad_transactions (user_id, amount, title, category, created_at)
select '00000000-0000-0000-0000-0000000000f6', a, 'n' || i, 'البقالة', pg_temp.at(i) from (values (11, 100), (9, 100), (8, 100), (1, 30)) v(i, a);
select pg_temp.who('00000000-0000-0000-0000-0000000000f6');
select pg_temp.check(pg_temp.fact(public.zad_view_analysis(30), 'payday_week') is null, 'twelve days into a cycle there is no rest to compare with');

select pg_temp.who('00000000-0000-0000-0000-0000000000a7');
do $$
declare
  r jsonb := public.zad_view_analysis(30);
  f jsonb;
begin
  perform pg_temp.check(r -> 'period' ->> 'currency' = 'KWD' and (r -> 'totals' ->> 'spent')::numeric = 0.375, 'three-decimal currency keeps fils');
  perform pg_temp.check((select sum((d ->> 'spent')::numeric) from jsonb_array_elements(r -> 'points') d) = (r -> 'totals' ->> 'spent')::numeric, 'the days add up to the fils total');
  perform pg_temp.check((select sum((c ->> 'amount')::numeric) from jsonb_array_elements(r -> 'categories') c) = (r -> 'totals' ->> 'spent')::numeric, 'the categories add up to the fils total');
  perform pg_temp.check(pg_temp.fact(r, 'price_rise') is null, 'a text price does not raise, and a changed quantity invents no rise');
  f := pg_temp.fact(r, 'category_moved');
  perform pg_temp.check(f -> 'facts' ->> 'category' = 'الفواتير' and (f -> 'facts' ->> 'now')::numeric = 0 and (f -> 'facts' ->> 'prev')::numeric = 0.375 and f -> 'days' = '[]'::jsonb, 'a stopped category keeps sub-unit prev and empty days');
end $$;

select pg_temp.who('00000000-0000-0000-0000-0000000000d4');
select pg_temp.check(public.zad_view_analysis(30) = '{"ok": false, "reason": "minor_no_budget"}'::jsonb, 'a child gets no numbers');

reset role;
select set_config('request.jwt.claims', '{}', false);
do $$ begin
  begin perform public.zad_view_analysis(30); raise exception 'FAIL: answered without an account'; exception when insufficient_privilege then raise notice 'ok: no account, no answer'; end;
end $$;
select pg_temp.check(not has_function_privilege('anon', 'public.zad_view_analysis(integer)', 'execute') and has_function_privilege('authenticated', 'public.zad_view_analysis(integer)', 'execute'), 'signed in only');
