-- The forecast spent almost nothing: zad_forward_ledger took `velocity` from zad_budget_state as money a day, but it is a ratio
-- (spent against the plan). A home spending 426 a day was projected at 0.22 a day, so «will the money last?» was always yes.
-- Now the pace is real money a day. Everything else in the function is the body of 20261231920000.
-- Undo: run the function body of 20261231920000_forward_ledger_one_runout.sql again.

create or replace function public.zad_forward_ledger(p_user uuid, p_days integer default 30, p_tz text default 'UTC'::text)
 returns jsonb
 language sql
 stable security definer
 set search_path to 'public'
as $function$
with guard as (
  -- Same shape as the other SECURITY DEFINER readers: a signed-in caller may only ask
  -- about themselves; service_role (auth.uid() null) may ask about anyone.
  select case
    when auth.uid() is not null and auth.uid() <> p_user
      then null::uuid
    else p_user
  end as uid,
  greatest(1, least(coalesce(p_days, 30), 120)) as horizon
),
st as (
  select g.uid, g.horizon, public.zad_budget_state(g.uid, p_tz) as s
  from guard g where g.uid is not null
),
facts as (
  select uid, horizon,
    (s->>'as_of')::date as as_of,
    coalesce((s->>'balance')::numeric, 0) as opening,
    s->>'currency' as currency,
    (s->>'cycle_end')::date as cycle_end
  from st
),
-- Money a day by the rule of paydayOdds.ts: the last 28 completed days, counted from the first one with a spend.
-- A bill is left out, because it is subtracted on its own day below.
base as (
  select f.*, coalesce(p.burn, 0)::numeric as burn, coalesce(p.days, 0) as pace_days
  from facts f
  left join lateral (
    select sum(t.amount) / (f.as_of - min((t.created_at at time zone p_tz)::date)) as burn,
           f.as_of - min((t.created_at at time zone p_tz)::date) as days
    from zad_transactions t
    where t.user_id = f.uid and t.txn_kind = 'expense' and t.amount > 0 and t.linked_obligation_id is null
      and (t.created_at at time zone p_tz)::date >= f.as_of - 28 and (t.created_at at time zone p_tz)::date < f.as_of
      and not exists (select 1 from zad_obligations o where o.user_id = f.uid and o.active
                       and (o.amount = t.amount or lower(btrim(o.title)) = lower(btrim(t.title))))
      and not exists (select 1 from zad_subscriptions s where s.user_id = f.uid and s.is_active
                       and (s.amount = t.amount or lower(btrim(s.title)) = lower(btrim(t.title))))
  ) p on true
),
days as (
  select b.*, gs::date as d, (gs::date - b.as_of) as idx
  from base b, generate_series(b.as_of + 1, b.as_of + b.horizon, interval '1 day') gs
),
ev as (
  select d.d, 'obligation'::text as kind, o.title, (-o.amount)::numeric as amount
  from days d
  join zad_obligations o on o.user_id = d.uid and o.active
  where public.zad_obligation_next_due(o.recurrence, o.due_day, o.due_date, d.d - 1) = d.d
  union all
  select d.d, 'subscription', s.title, (-s.amount)::numeric
  from days d
  join zad_subscriptions s on s.user_id = d.uid and s.is_active
  where public.zad_subscription_next_renewal(s.renewal_date, s.due_day, s.billing_cycle, d.d - 1) = d.d
),
per_day as (
  select d.d, d.idx, d.opening, d.burn,
    coalesce((select sum(amount) from ev where ev.d = d.d), 0) as day_events,
    coalesce(
      (select jsonb_agg(jsonb_build_object('kind', kind, 'title', title, 'amount', amount))
       from ev where ev.d = d.d),
      '[]'::jsonb
    ) as events
  from days d
),
running as (
  select d, idx, events,
    round(
      opening - burn * idx
      + sum(day_events) over (order by d rows between unbounded preceding and current row),
      2
    ) as balance
  from per_day
),
-- نفس «فاضل كام يوم» بتاع التطبيق (20261231910000): أصناف العميل وعيلته. ماشية الرصيد فوق مابتقراش المخزن.
runout as (
  select r.item_name, r.days_left, r.confidence
  from base b
  cross join lateral private.zad_pantry_runout(b.uid) r
  join zad_inventory i on i.id = r.item_id and i.quantity > 0
),
stock as (
  select item_name, floor(days_left)::int as days_left, confidence
  from runout where days_left is not null
),
unknown_stock as (
  select item_name from runout where days_left is null
)
select case when (select count(*) from base) = 0 then null::jsonb else jsonb_build_object(
  'as_of', (select as_of from base),
  'currency', (select currency from base),
  'horizon_days', (select horizon from base),
  'opening_balance', (select opening from base),
  'daily_burn', (select round(burn, 2) from base),
  -- How many days the pace was measured on: under a week it is a first guess.
  'pace_days', (select pace_days from base),
  'cycle_end', (select cycle_end from base),
  -- The headline: the first day the projection crosses zero, or null if it never does.
  'first_negative', (
    select jsonb_build_object('date', d, 'balance', balance)
    from running where balance < 0 order by d limit 1
  ),
  'lowest', (
    select jsonb_build_object('date', d, 'balance', balance)
    from running order by balance asc, d asc limit 1
  ),
  -- Only days something actually happens. A 30-row array where 28 rows are "nothing
  -- happened" is noise in a prompt and noise on a screen.
  'event_days', (
    select coalesce(jsonb_agg(jsonb_build_object('date', d, 'balance', balance, 'events', events) order by d), '[]'::jsonb)
    from running where jsonb_array_length(events) > 0
  ),
  'stockouts', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'item_name', item_name, 'days_left', days_left,
      'date', (select as_of from base) + days_left,
      'confidence', confidence
    ) order by days_left), '[]'::jsonb)
    from stock where days_left <= (select horizon from base)
  ),
  -- Named, not silently omitted: "I don't know how fast you get through this" is a real
  -- answer and the only honest one until zad_consumption has a cycle for the item.
  'stock_unknown', (
    select coalesce(jsonb_agg(item_name order by item_name), '[]'::jsonb) from unknown_stock
  )
) end;
$function$;

revoke execute on function public.zad_forward_ledger(uuid, int, text) from public, anon, authenticated;
grant execute on function public.zad_forward_ledger(uuid, int, text) to service_role;
