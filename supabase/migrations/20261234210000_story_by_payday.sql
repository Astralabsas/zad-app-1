-- «حكاية الشهر» follows the customer's own month, pay day to pay day. It was the 1st to the 1st for everybody, so a home
-- paid on the 25th heard one figure made of two salaries, and it never matched the cycle on the budget screen.
--   • The month told is the one zad_budget_period() says (an early salary included), compared with the one before it.
--     No budget row: the calendar month, as before.
--   • A calendar month keeps 'month'. Any other says its first and last day in 'from' and 'to'.
--   • Told at 18:00 local on the first day of the new month or in the three days after it, because a salary that came
--     early is often confirmed a day late. The dedupe key keeps it to one story a month.
-- The timer stays as it is. Rollback: supabase/sql/rollback/20261234210000_story_by_payday.sql

create or replace function public.zad_monthly_story_facts(p_user uuid, p_month date)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public'
as $fn$
declare
  v_zone text;
  v_start date;
  v_end date;
  v_before date;
  v_from timestamptz;
  v_to timestamptz;
  v_prev_from timestamptz;
  v_spent numeric;
  v_prev numeric;
  v_n int;
  v_days int;
  v_tops jsonb;
  v_weeks jsonb;
  v_learned jsonb;
  v_currency text;
begin
  select public.zad_market_timezone(u.country), u.currency into v_zone, v_currency from public.zad_users u where u.id = p_user;
  v_zone := coalesce(v_zone, 'Africa/Cairo');

  select p.period_start, p.period_end into v_start, v_end
    from public.zad_budget_period((p_month + time '12:00') at time zone v_zone, p_user) p;
  v_start := coalesce(v_start, date_trunc('month', p_month)::date);
  v_end := coalesce(v_end, (v_start + interval '1 month')::date);
  select p.period_start into v_before
    from public.zad_budget_period((v_start - 1 + time '12:00') at time zone v_zone, p_user) p;
  v_before := coalesce(v_before, (v_start - interval '1 month')::date);

  v_from := v_start::timestamp at time zone v_zone;
  v_to := v_end::timestamp at time zone v_zone;
  v_prev_from := v_before::timestamp at time zone v_zone;

  select coalesce(sum(t.amount), 0), count(*), count(distinct (t.created_at at time zone v_zone)::date)
    into v_spent, v_n, v_days
    from public.zad_transactions t
   where t.user_id = p_user and t.txn_kind = 'expense' and t.counts_toward_budget is not false
     and t.created_at >= v_from and t.created_at < v_to;
  if v_n < 5 then
    return null;
  end if;

  select coalesce(sum(t.amount), 0) into v_prev
    from public.zad_transactions t
   where t.user_id = p_user and t.txn_kind = 'expense' and t.counts_toward_budget is not false
     and t.created_at >= v_prev_from and t.created_at < v_from;

  select coalesce(jsonb_agg(jsonb_build_object('name', c.cat, 'amount', round(c.total)) order by c.total desc), '[]'::jsonb)
    into v_tops
    from (
      select coalesce(nullif(trim(t.category), ''), 'غير مصنّف') as cat, sum(t.amount) as total
        from public.zad_transactions t
       where t.user_id = p_user and t.txn_kind = 'expense' and t.counts_toward_budget is not false
         and t.created_at >= v_from and t.created_at < v_to
       group by 1 order by 2 desc limit 3
    ) c;

  select jsonb_build_object(
           'count', count(*),
           'highest', (array_agg(jsonb_build_object('from', w.wk, 'spent', round(w.total)) order by w.total desc))[1],
           'lowest', (array_agg(jsonb_build_object('from', w.wk, 'spent', round(w.total)) order by w.total asc))[1]
         )
    into v_weeks
    from (
      select greatest(date_trunc('week', t.created_at at time zone v_zone)::date, v_start) as wk,
             sum(t.amount) as total
        from public.zad_transactions t
       where t.user_id = p_user and t.txn_kind = 'expense' and t.counts_toward_budget is not false
         and t.created_at >= v_from and t.created_at < v_to
       group by 1
    ) w;

  select coalesce(jsonb_agg(l.note order by l.answered_at), '[]'::jsonb) into v_learned
    from public.zad_house_learnings l
   where l.user_id = p_user and l.answer = 'yes' and l.answered_at >= v_from and l.answered_at < v_to;

  return jsonb_build_object(
    'time_zone', v_zone,
    'currency', v_currency,
    'spent', round(v_spent),
    'last_month_spent', round(v_prev),
    'change_pct', case when v_prev > 0 then round(100 * (v_spent - v_prev) / v_prev) end,
    'txn_count', v_n,
    'days_with_spending', v_days,
    'top_categories', v_tops,
    'weeks', v_weeks,
    'learned', v_learned,
    'source', 'zad_transactions'
  ) || case
    when extract(day from v_start) = 1 and v_end = (v_start + interval '1 month')::date
      then jsonb_build_object('month', to_char(v_start, 'YYYY-MM'))
    else jsonb_build_object('from', v_start, 'to', v_end - 1)
  end;
end
$fn$;

revoke all on function public.zad_monthly_story_facts(uuid, date) from public, anon, authenticated;
grant execute on function public.zad_monthly_story_facts(uuid, date) to service_role;

create or replace function public.zad_enqueue_monthly_story(p_now timestamptz default now())
returns integer
language plpgsql
security definer
set search_path to 'public'
as $fn$
declare
  v_inserted int;
begin
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select f.user_id, 'monthly_story', f.facts, 'monthly_story:' || coalesce(f.facts ->> 'month', f.facts ->> 'from')
    from (
      select s.user_id,
             case when s.today - s.started between 0 and 3 then public.zad_monthly_story_facts(s.user_id, s.started - 1) end as facts
        from (
          -- 18:00 local first: the timer asks every hour about every customer.
          select au.id as user_id, l.today,
                 coalesce((select p.period_start from public.zad_budget_period(p_now, au.id) p), date_trunc('month', l.today)::date) as started
            from auth.users au
            join public.zad_users u on u.id = au.id
            cross join lateral (select (p_now at time zone public.zad_market_timezone(u.country))::date as today) l
           where (au.last_sign_in_at > p_now - interval '14 days'
                  or exists (select 1 from public.zad_fcm_tokens t where t.user_id = au.id and t.updated_at > p_now - interval '14 days'))
             and extract(hour from p_now at time zone public.zad_market_timezone(u.country)) = 18
        ) s
      offset 0 -- the sums run once for each customer, not once for each use of facts
    ) f
   where f.facts is not null
  on conflict (user_id, dedupe_key) do nothing;
  get diagnostics v_inserted = row_count;
  return v_inserted;
end
$fn$;

revoke all on function public.zad_enqueue_monthly_story(timestamptz) from public, anon, authenticated;
grant execute on function public.zad_enqueue_monthly_story(timestamptz) to service_role;
