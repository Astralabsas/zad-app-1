-- 20261234210000: «حكاية الشهر» runs from pay day to pay day. Pay day 25 in Cairo unless a case says otherwise.
\set ON_ERROR_STOP on
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
create or replace function pg_temp.id(n text) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000000' || case n when 'pay' then 'f1' when 'cal' then 'f2' else 'f3' end)::uuid $$;
create or replace function pg_temp.keys(p_user uuid) returns text language sql as $$
  select string_agg(dedupe_key, ',' order by dedupe_key) from public.zad_voice_moments where user_id = p_user and moment = 'monthly_story' $$;
insert into auth.users (id, last_sign_in_at)
  select pg_temp.id(u), '2099-01-01' from unnest(array['pay', 'cal', 'bare']) u;
insert into public.zad_users (id, country, currency, cycle_start_day, cycle_anchor)
  select pg_temp.id(u), 'EG', 'EGP', case u when 'pay' then 25 end, 'day_of_month' from unnest(array['pay', 'cal', 'bare']) u;
delete from public.zad_user_budget where user_id = pg_temp.id('bare');
-- The month before (25 Oct to 24 Nov): 1000. The month told (25 Nov to 24 Dec): six expenses, 1500 in all.
-- Both edges in Cairo time: 24 Nov 23:30 is the old month, 24 Dec 23:30 this one, 25 Dec 00:30 the next.
insert into public.zad_transactions (user_id, amount, txn_kind, category, created_at)
  select pg_temp.id(u), t.amount, 'expense', 'بقالة', t.at::timestamp at time zone 'Africa/Cairo'
    from unnest(array['pay', 'cal', 'bare']) u
   cross join (values (400, '2026-10-30 12:00'), (600, '2026-11-24 23:30'), (500, '2026-11-25 00:30'), (400, '2026-11-28 12:00'),
                      (300, '2026-12-05 12:00'), (100, '2026-12-10 12:00'), (100, '2026-12-15 12:00'), (100, '2026-12-24 23:30'), (900, '2026-12-25 00:30')) t(amount, at);

select pg_temp.ok(public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-24') @> '{"from": "2026-11-25", "to": "2026-12-24", "spent": 1500, "last_month_spent": 1000, "change_pct": 50, "txn_count": 6}',
  'the month told is the one between two pay days, next to the one before it: ' || public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-24')::text);
select pg_temp.ok(not public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-24') ? 'month', 'a pay month has no calendar name');
select pg_temp.ok(public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-24') -> 'weeks' -> 'highest' = '{"from": "2026-11-25", "spent": 900}',
  'its first week starts on pay day, not on the Monday before it');
select pg_temp.ok((public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-24') ->> 'spent')::numeric = (select sum(t.amount) from public.zad_transactions t
  join public.zad_budget_period('2026-12-20 12:00Z', pg_temp.id('pay')) p on t.created_at >= p.starts_at and t.created_at < p.ends_at where t.user_id = pg_temp.id('pay')),
  'the same figure as the cycle on the budget screen');
select pg_temp.ok(public.zad_monthly_story_facts(pg_temp.id(u), '2026-12-31') @> '{"month": "2026-12", "spent": 1500, "last_month_spent": 1500}',
  'no pay day, or no budget row at all: the calendar month as before') from unnest(array['cal', 'bare']) u;
select pg_temp.ok(not public.zad_monthly_story_facts(pg_temp.id('cal'), '2026-12-31') ? 'from', 'and it is named by its month');

-- When it is told. 18:00 in Cairo is 16:00 UTC in winter.
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-24 16:37Z') = 0, 'not on the last day of the month');
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-25 15:37Z') = 0, 'not before 18:00 on pay day');
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-25 16:37Z') = 1 and pg_temp.keys(pg_temp.id('pay')) = 'monthly_story:2026-11-25', 'on pay day at 18:00, only to the one paid that day');
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-26 16:37Z') = 0 and public.zad_enqueue_monthly_story('2026-12-28 16:37Z') = 0, 'said once');
select pg_temp.ok(public.zad_enqueue_monthly_story('2027-01-01 16:37Z') = 2 and pg_temp.keys(pg_temp.id('cal')) = 'monthly_story:2026-12' and pg_temp.keys(pg_temp.id('pay')) = 'monthly_story:2026-11-25',
  'the 1st is for the calendar homes, not a second story for the one paid on the 25th');

-- The salary came on 20 December and was confirmed on the 22nd: the month closes on the 19th, and is told late, once.
delete from public.zad_voice_moments where user_id = pg_temp.id('pay');
update public.zad_user_budget set early_cycle_start = '2026-12-20' where user_id = pg_temp.id('pay');
insert into public.zad_transactions (user_id, amount, txn_kind, created_at) values (pg_temp.id('pay'), 50, 'expense', '2026-12-18 12:00Z');
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-22 16:37Z') = 1, 'confirmed two days late, still told');
select pg_temp.ok((select facts @> '{"from": "2026-11-25", "to": "2026-12-19", "spent": 1450, "last_month_spent": 1000}' from public.zad_voice_moments where user_id = pg_temp.id('pay')),
  'the early salary closes the month the day before it');
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-25 16:37Z') = 0, 'and the usual pay day tells nothing again');
delete from public.zad_voice_moments where user_id = pg_temp.id('pay');
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-24 16:37Z') = 0, 'four days on it is old news');

-- Pay day 30: the month closes on the 29th and is told on the 30th.
update public.zad_users set cycle_start_day = 30 where id = pg_temp.id('pay');
update public.zad_user_budget set early_cycle_start = null where user_id = pg_temp.id('pay');
select pg_temp.ok(public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-29') @> '{"from": "2026-11-30", "to": "2026-12-29", "txn_count": 6, "spent": 1550}',
  'paid on the 30th: ' || public.zad_monthly_story_facts(pg_temp.id('pay'), '2026-12-29')::text);
select pg_temp.ok(public.zad_enqueue_monthly_story('2026-12-30 16:37Z') = 1, 'told on the 30th at 18:00');
\echo story_by_payday: all checks passed
