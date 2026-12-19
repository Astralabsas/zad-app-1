-- 20261233090000: a salary that comes early opens the new cycle that day, once, and the usual pay day stays.
\set ON_ERROR_STOP on
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
create or replace function pg_temp.b(p_on date, p_early date) returns text language sql as $$
  select cycle_start || '..' || cycle_end from public.zad_cycle_bounds_early(p_on, 25, 'day_of_month', 'EG', p_early) $$;

-- Pay day 25, paid on 20 December.
select pg_temp.ok(pg_temp.b('2026-12-19', '2026-12-20') = '2026-11-25..2026-12-20', 'the old cycle closes on the early pay day');
select pg_temp.ok(pg_temp.b('2026-12-20', '2026-12-20') = '2026-12-20..2027-01-25', 'the new one opens that day');
select pg_temp.ok(pg_temp.b('2026-12-25', '2026-12-20') = '2026-12-20..2027-01-25', 'the usual day does not restart it');
select pg_temp.ok(pg_temp.b('2027-01-24', '2026-12-20') = '2026-12-20..2027-01-25', 'it lasts to the next pay day');
select pg_temp.ok(pg_temp.b('2027-01-25', '2026-12-20') = '2027-01-25..2027-02-25', 'then everything is back to the usual day');
select pg_temp.ok(pg_temp.b('2026-11-10', '2026-12-20') = '2026-10-25..2026-11-25', 'an older cycle is untouched');
select pg_temp.ok(pg_temp.b('2026-12-21', null) = '2026-11-25..2026-12-25', 'no early pay: as before');
select pg_temp.ok(pg_temp.b('2026-12-21', '2026-12-05') = '2026-11-25..2026-12-25', 'twenty days ahead is not early pay');
select pg_temp.ok(pg_temp.b('2026-12-26', '2026-12-25') = '2026-12-25..2027-01-25', 'on the day itself nothing changes');
select pg_temp.ok((select count(*) from generate_series(date '2026-11-01', date '2027-03-31', interval '1 day') d
   cross join lateral public.zad_cycle_bounds_early(d::date, 25, 'day_of_month', 'EG', '2026-12-20') x
   where not (x.cycle_start <= d::date and d::date < x.cycle_end)) = 0, 'every day falls inside its own cycle');
select pg_temp.ok((select cycle_start || '..' || cycle_end from public.zad_cycle_bounds_early('2026-12-21', null, null, 'EG', '2026-12-20')) = '2026-12-01..2027-01-01',
  'no pay day known: the calendar month');

-- Through the door and into the budget, with the usual day five days from now.
\set u '''00000000-0000-0000-0000-0000000000b1'''
select set_config('t.today', ((now() at time zone 'Africa/Cairo')::date)::text, false);
update public.zad_users set country = 'EG', monthly_limit = 3000, cycle_anchor = 'day_of_month',
  cycle_start_day = extract(day from current_setting('t.today')::date + 5)::int where id = :u;
delete from public.zad_transactions where user_id = :u;
insert into public.zad_transactions (user_id, amount, txn_kind, created_at) values (:u, 900, 'expense', now() - interval '3 days');
select pg_temp.ok((public.zad_budget_state_legacy(:u) ->> 'spent')::numeric = 900, 'before: the old cycle''s spending counts');
select pg_temp.ok((public.zad_intent_settings(:u, 'settings.cycle_start_set', jsonb_build_object('early_start', current_setting('t.today')), now()) ->> 'ok')::boolean,
  'the door accepts an early start');
select pg_temp.ok((public.zad_budget_state_legacy(:u) ->> 'spent')::numeric = 0, 'after: the new cycle starts clean');
select pg_temp.ok((public.zad_budget_state_legacy(:u) ->> 'cycle_start') = current_setting('t.today'), 'the state says it started today');
select pg_temp.ok((select period_start from public.zad_budget_period(now(), :u)) = current_setting('t.today')::date, 'the period agrees with the state');
select pg_temp.ok((select cycle_start_day from public.zad_users where id = :u) = extract(day from current_setting('t.today')::date + 5)::int, 'the usual pay day is untouched');
update public.zad_users set monthly_limit = 3500 where id = :u;
select pg_temp.ok((select early_cycle_start from public.zad_user_budget where user_id = :u) is not null, 'a new limit keeps the early start');
select public.zad_intent_settings(:u, 'settings.cycle_start_set', jsonb_build_object('day', (select cycle_start_day from public.zad_users where id = :u)), now());
select pg_temp.ok((select early_cycle_start from public.zad_user_budget where user_id = :u) is null, 'naming the pay day takes the early start back');
select pg_temp.ok(public.zad_intent_settings(:u, 'settings.cycle_start_set', jsonb_build_object('early_start', current_setting('t.today')::date + 1), now()) ->> 'reason' = 'early_start_invalid',
  'not in the future');
update public.zad_users set cycle_start_day = extract(day from current_setting('t.today')::date)::int where id = :u;
select pg_temp.ok(public.zad_intent_settings(:u, 'settings.cycle_start_set', jsonb_build_object('early_start', current_setting('t.today')), now()) ->> 'reason' = 'not_before_payday',
  'on the pay day itself there is nothing early');

-- The «is this the salary?» button: early keeps the usual day, late moves it.
update public.zad_users set cycle_start_day = extract(day from current_setting('t.today')::date + 5)::int where id = :u;
insert into public.zad_transactions (id, user_id, amount, txn_kind, created_at) values ('00000000-0000-0000-0000-00000000aa01', :u, 12000, 'income', now());
insert into public.zad_voice_moments (id, user_id, moment, facts) values ('00000000-0000-0000-0000-00000000ab01', :u, 'salary_cycle',
  jsonb_build_object('day', extract(day from current_setting('t.today')::date)::int, 'txn_id', '00000000-0000-0000-0000-00000000aa01'));
select pg_temp.ok((public.zad_salary_cycle_service(:u, '00000000-0000-0000-0000-00000000ab01', true) ->> 'early')::boolean, 'the button knows it is early');
select pg_temp.ok((select cycle_start_day from public.zad_users where id = :u) = extract(day from current_setting('t.today')::date + 5)::int, 'and leaves the usual day');
select pg_temp.ok((select early_cycle_start from public.zad_user_budget where user_id = :u) = current_setting('t.today')::date, 'and opens the cycle today');
update public.zad_users set cycle_start_day = extract(day from current_setting('t.today')::date - 3)::int where id = :u;
insert into public.zad_voice_moments (id, user_id, moment, facts) values ('00000000-0000-0000-0000-00000000ab02', :u, 'salary_cycle',
  jsonb_build_object('day', extract(day from current_setting('t.today')::date)::int, 'txn_id', '00000000-0000-0000-0000-00000000aa01'));
select public.zad_salary_cycle_service(:u, '00000000-0000-0000-0000-00000000ab02', true);
select pg_temp.ok((select cycle_start_day from public.zad_users where id = :u) = extract(day from current_setting('t.today')::date)::int, 'late pay still moves the day');

-- Cards wait a day.
insert into public.telegram_pending_writes default values;
insert into public.telegram_pending_pharmacy default values;
select pg_temp.ok((select min(expires_at) from (select expires_at from public.telegram_pending_writes union all select expires_at from public.telegram_pending_pharmacy) x)
  > now() + interval '23 hours', 'a receipt or medicine card waits a day');

-- The bank-reading alert: once in four days.
create trigger zad_bank_off_tells after insert on public.zad_product_events for each row execute function public.zad_bank_off_tells();
insert into public.zad_product_events (user_id, name) values (:u, 'bank.stalled'), (:u, 'bank.off');
select pg_temp.ok((select count(*) from public.agent_tasks where user_id = :u) = 1, 'one alert, not one per event');
update public.agent_tasks set created_at = now() - interval '5 days';
insert into public.zad_product_events (user_id, name) values (:u, 'bank.stalled');
select pg_temp.ok((select count(*) from public.agent_tasks where user_id = :u) = 2, 'after four days it may say it again');
\echo early_payday: all checks passed
