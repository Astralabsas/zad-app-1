-- zad_view_pantry: the same rule as private.zad_pantry_runout after 20261233220000, the days since the last reading
-- come off the estimate. Only the seen CTE and the days_left line changed from 20261129120000.
-- Rollback: re-apply zad_view_pantry from 20261129120000.

create or replace function public.zad_view_pantry()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  c_max_error_days constant numeric := 1.0;
  v_minor boolean;
  v_err numeric; v_judged int;
  v_promise_ok boolean;
  v_total int; v_low int; v_out int; v_exp int; v_risk int; v_prom int;
  v_items jsonb := '[]'::jsonb; v_promise jsonb := '[]'::jsonb;
  v_actions jsonb := '[]'::jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  v_minor := public.zad_is_minor_user(v_me);
  select s.m, s.n into v_err, v_judged from public.zad_forecast_slack_runs_out(v_me) s;
  v_promise_ok := not v_minor and v_err is not null and v_err <= c_max_error_days;

  with home as (
    select v_me as uid
    union
    select m.user_id from public.family_members m
     where m.family_id in (select public.get_my_family_ids()) and m.user_id is not null
  ),
  inv as (
    select i.id, i.item_name, i.quantity, i.low_stock_threshold, i.restock_mode, i.expiry_date, i.created_at,
           private.zad_product_canonical_for(v_me, i.item_name) as canon
      from public.zad_inventory i
     where i.user_id = v_me
        or (i.family_id is not null and i.family_id in (select public.get_my_family_ids()))
     limit 400
  ),
  -- Same rule as private.zad_pantry_runout: the days since the last reading are already gone.
  seen as (
    select inv.id,
           -- Whole days: the same minute's reading is not a day of use.
           greatest(0, floor(extract(epoch from now() - greatest(max(o.observed_at), inv.created_at)) / 86400))::numeric as passed
      from inv
      left join public.zad_inventory_observations o
        on o.user_id in (select uid from home) and o.item_name in (inv.canon, inv.item_name)
     group by inv.id, inv.created_at
  ),
  rate as (
    select inv.id,
           max(c.avg_daily_qty) filter (where c.avg_daily_qty > 0) as avg_daily_qty,
           coalesce(bool_or(c.rate_known and c.avg_daily_qty > 0), false) as known
      from inv
      join public.zad_consumption c
        on c.user_id in (select uid from home) and c.item_name in (inv.canon, inv.item_name)
     group by inv.id
  ),
  judged as (
    select inv.id, inv.item_name, inv.quantity, inv.low_stock_threshold, inv.restock_mode, inv.expiry_date,
           case when r.avg_daily_qty > 0 then greatest(0, round(inv.quantity / r.avg_daily_qty::numeric - s.passed, 1)) end as days_left,
           coalesce(r.known, false) as known
      from inv left join rate r on r.id = inv.id left join seen s on s.id = inv.id
  ),
  rated as (
    select j.id, j.item_name as name, j.quantity, j.days_left, j.known,
           case when j.quantity <= 0 then 'out'
                when (j.low_stock_threshold is not null and j.quantity <= j.low_stock_threshold)
                  or (j.days_left is not null and j.days_left <= 2) then 'low'
                else 'ok' end as level,
           (v_promise_ok and j.known and j.quantity > 0 and j.restock_mode is distinct from 'occasional'
              and j.days_left is not null and j.days_left <= 2) as promise,
           (case when j.expiry_date ~ '^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])'
                 then substring(j.expiry_date from 1 for 10)::date between current_date and current_date + 7
                 else false end) as expiring
      from judged j
  ),
  ranked as (
    select r.*, row_number() over (order by (r.level = 'out') desc, r.promise desc, r.days_left asc nulls last, r.name) as ord
      from rated r
  )
  select (select count(*) from rated),
         (select count(*) from rated where level = 'low'),
         (select count(*) from rated where level = 'out'),
         (select count(*) from rated where expiring),
         (select count(*) from rated where quantity > 0 and days_left is not null and days_left <= 2),
         (select count(*) from rated where promise),
         case when v_minor then '[]'::jsonb else coalesce((
           select jsonb_agg(jsonb_build_object('id', k.id, 'name', k.name, 'days_left', k.days_left, 'level', k.level,
                                               'confidence', case when k.days_left is null then null when k.known then 'known' else 'approximate' end,
                                               'promise_48h', k.promise) order by k.ord)
             from ranked k where k.ord <= 12 and (k.level <> 'ok' or k.days_left is not null)), '[]'::jsonb) end,
         case when v_minor then '[]'::jsonb else coalesce((
           select jsonb_agg(jsonb_build_object('id', k.id, 'name', k.name, 'days_left', k.days_left) order by k.days_left, k.name)
             from ranked k where k.promise), '[]'::jsonb) end
    into v_total, v_low, v_out, v_exp, v_risk, v_prom, v_items, v_promise;

  if v_low + v_out > 0 then v_actions := v_actions || jsonb_build_array(jsonb_build_object('id', 'restock', 'label', 'كمّل الناقص')); end if;
  if v_exp > 0 then v_actions := v_actions || jsonb_build_array(jsonb_build_object('id', 'use_expiring', 'label', 'استهلك اللي هيخلص صلاحيته')); end if;
  v_actions := v_actions || jsonb_build_array(jsonb_build_object('id', 'add_item', 'label', 'ضيف صنف'));

  return jsonb_build_object(
    'ok', true, 'view', 'pantry',
    'numbers', jsonb_build_object(
      'inventory_items', public.zad_view_num(v_total, 'zad_inventory.id'),
      'low_stock', public.zad_view_num(v_low, 'zad_inventory.quantity<=low_stock_threshold'),
      'out_of_stock', public.zad_view_num(v_out, 'zad_inventory.quantity'),
      'expiring_7d', public.zad_view_num(v_exp, 'zad_inventory.expiry_date'),
      'at_risk_48h', public.zad_view_num(case when v_minor then null else v_risk end, 'zad_consumption.avg_daily_qty'),
      'runs_out_48h', public.zad_view_num(case when v_minor then null else v_prom end, 'zad_forecasts.runs_out'),
      'forecast_error_days', public.zad_view_num(case when v_minor then null else v_err end, 'zad_forecast_slack_runs_out'),
      'forecast_judged', public.zad_view_num(case when v_minor then null else v_judged end, 'zad_forecasts.outcome')),
    'promise_48h', v_promise,
    'items', v_items,
    'sections', to_jsonb(case when v_minor then array[]::text[] else array['promise_48h', 'items'] end),
    'available_actions', v_actions);
end $$;
revoke all on function public.zad_view_pantry() from public, anon;
grant execute on function public.zad_view_pantry() to authenticated;
