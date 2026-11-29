-- شاشتا «المخزن» و«الصيدلية» (قرار المالك ٢٠٢٦-١١-٢٩): قراية بس، نفس غلاف zad_view_house (ok, view, numbers {value, source}, available_actions).
--
-- zad_view_pantry: وعد الـ٤٨ ساعة (P3.8). الصنف بيتوعد بـ«هيخلص خلال ٤٨ ساعة» بس لو:
--   (١) معدل استهلاكه معروف فعلاً (zad_consumption.rate_known) مش تقدير،
--   (٢) أيامه الباقية ≤ ٢،
--   (٣) غلط البيت المقاس تحت الحد: وسيط |الفعلي − المتوقع| بالأيام في توقعات «هيخلص» المقفولة (zad_forecast_slack_runs_out،
--       ٥ أحكام على الأقل) ≤ c_max_error_days = ١ يوم.
--   غير كده الصنف بيتعرض من غير وعد (promise_48h = false) وبيتعد في «معرّض للخلاص» بس. الأيام الباقية = الكمية ÷ المعدل زي zad_pantry_learning
--   (نفس القاعدة، من غير الكتابة اللي في الأخيرة: دي volatile بتسجّل رهانات، والعرض مابيكتبش).
--   security definer عشان القراية بتعدي على zad_consumption لكل أفراد البيت؛ النطاق بيتحدد بإيدينا (أصناف المنادي وعيلته).
--   القاصر: أرقام العدّ بس، من غير أصناف ولا وعد.
--
-- zad_view_pharmacy: أدوية المنادي (أرقام) + أدوية العيلة المرئية له بقواعد RLS الموجودة (بالغ يشوف غير الـis_private، والموافقة بتكشف
--   الباقي). من غير security definer عشان RLS تشتغل. القاصر: ok=false reason='minor_no_pharmacy'.
--   «فايتة» = zad_pharmacy_doses.status = 'missed' آخر ٧ أيام. الجرعة الجاية من dose_times (HH:MM بتوقيت بلد المستخدم).
--   الأيام الباقية = remaining_quantity ÷ (daily_dose_count × units_per_dose). خلصان = صفر لدوا is_recurring؛ قليل ≤ ٣ أيام؛
--   قرّب تعيد الطلب = أكتر من ٣ وأقل من أو يساوي ٧.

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
    select i.id, i.item_name, i.quantity, i.low_stock_threshold, i.restock_mode, i.expiry_date,
           private.zad_product_canonical_for(v_me, i.item_name) as canon
      from public.zad_inventory i
     where i.user_id = v_me
        or (i.family_id is not null and i.family_id in (select public.get_my_family_ids()))
     limit 400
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
           case when r.avg_daily_qty > 0 then round(inv.quantity / r.avg_daily_qty::numeric, 1) end as days_left,
           coalesce(r.known, false) as known
      from inv left join rate r on r.id = inv.id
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
      'forecast_error_days', public.zad_view_num(v_err, 'zad_forecast_slack_runs_out'),
      'forecast_judged', public.zad_view_num(v_judged, 'zad_forecasts.outcome')),
    'promise_48h', v_promise,
    'items', v_items,
    'sections', to_jsonb(case when v_minor then array[]::text[] else array['promise_48h', 'items'] end),
    'available_actions', v_actions);
end $$;
revoke all on function public.zad_view_pantry() from public, anon;
grant execute on function public.zad_view_pantry() to authenticated;

create or replace function public.zad_view_pharmacy()
returns jsonb language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_tz text; v_today date;
  v_active int; v_missed int; v_low int; v_out int; v_soon int; v_others int;
  v_next jsonb; v_items jsonb; v_family jsonb;
  v_actions jsonb := '[]'::jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_i_am_minor() then return jsonb_build_object('ok', false, 'reason', 'minor_no_pharmacy'); end if;

  select coalesce(public.zad_market_timezone(u.country), 'Africa/Cairo') into v_tz from public.zad_users u where u.id = v_me;
  v_tz := coalesce(v_tz, 'Africa/Cairo');
  v_today := (now() at time zone v_tz)::date;

  with rows_ as (
    select p.id, p.name, p.remaining_quantity as remaining, p.is_private,
           p.remaining_quantity / nullif(coalesce(p.daily_dose_count, 1) * coalesce(p.units_per_dose, 1), 0) as dl
      from public.zad_pharmacy_items p
     where p.user_id = v_me and (p.remaining_quantity > 0 or coalesce(p.is_recurring, false))
  ),
  leveled as (
    select r.id, r.name, r.remaining, r.is_private, round(r.dl, 1) as days_left,
           case when r.remaining <= 0 then 'out'
                when r.dl is not null and r.dl <= 3 then 'low'
                when r.dl is not null and r.dl <= 7 then 'reorder_soon'
                else 'ok' end as level
      from rows_ r
  ),
  ranked as (
    select l.*, row_number() over (order by case l.level when 'out' then 0 when 'low' then 1 when 'reorder_soon' then 2 else 3 end,
                                            l.days_left asc nulls last, l.name) as ord
      from leveled l
  )
  select (select count(*) from leveled where remaining > 0),
         (select count(*) from leveled where level = 'low' and remaining > 0),
         (select count(*) from leveled where level = 'out'),
         (select count(*) from leveled where level = 'reorder_soon'),
         coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'name', k.name, 'remaining', k.remaining, 'days_left', k.days_left,
                                                       'level', k.level, 'is_private', k.is_private) order by k.ord)
                     from ranked k where k.ord <= 20), '[]'::jsonb)
    into v_active, v_low, v_out, v_soon, v_items;

  select count(*) into v_missed from public.zad_pharmacy_doses d
   where d.user_id = v_me and d.status = 'missed' and d.scheduled_at >= now() - interval '7 days';

  -- الجرعة الجاية: أقرب موعد من dose_times (النهارده بعد دلوقتي، وإلا بكرة).
  select jsonb_build_object('name', n.name, 'at', n.at) into v_next
    from (
      select p.name, min(c.at) as at
        from public.zad_pharmacy_items p
        cross join lateral (
          select ((d.day + x.tm::time) at time zone v_tz) as at
            from unnest(string_to_array(p.dose_times, ',')) as x(tm)
            cross join (values (v_today), (v_today + 1)) as d(day)
           where x.tm ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
        ) c
       where p.user_id = v_me and p.remaining_quantity > 0 and p.dose_times is not null
         and not coalesce(p.has_invalid_dose_time, false) and c.at > now()
       group by p.name
    ) n
   order by n.at limit 1;

  -- أدوية أفراد تانيين في العيلة اللي RLS بتسمح بيها (الـis_private مستبعد بالسياسة، والقاصر مش هنا).
  select count(*) into v_others from public.zad_pharmacy_items p where p.user_id <> v_me and p.remaining_quantity > 0;
  select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name, 'remaining', o.remaining_quantity) order by o.name), '[]'::jsonb)
    into v_family
    from (select p.id, p.name, p.remaining_quantity from public.zad_pharmacy_items p
           where p.user_id <> v_me and p.remaining_quantity > 0 order by p.name limit 20) o;

  if v_low + v_out + v_soon > 0 then v_actions := v_actions || jsonb_build_array(jsonb_build_object('id', 'reorder', 'label', 'اطلب الدوا')); end if;
  v_actions := v_actions || jsonb_build_array(jsonb_build_object('id', 'add_medicine', 'label', 'ضيف دوا'));

  return jsonb_build_object(
    'ok', true, 'view', 'pharmacy',
    'numbers', jsonb_build_object(
      'medicines_active', public.zad_view_num(v_active, 'zad_pharmacy_items.remaining_quantity'),
      'missed_doses_7d', public.zad_view_num(v_missed, 'zad_pharmacy_doses.status'),
      'low_supply', public.zad_view_num(v_low, 'zad_pharmacy_items.remaining_quantity/daily_dose'),
      'out_of_supply', public.zad_view_num(v_out, 'zad_pharmacy_items.remaining_quantity'),
      'reorder_soon', public.zad_view_num(v_soon, 'zad_pharmacy_items.remaining_quantity/daily_dose'),
      'family_medicines_visible', public.zad_view_num(v_others, 'zad_pharmacy_items.is_private')),
    'next_dose', v_next,
    'items', v_items,
    'family_items', v_family,
    'sections', to_jsonb(array['items', 'family_items']),
    'available_actions', v_actions);
end $$;
revoke all on function public.zad_view_pharmacy() from public, anon;
grant execute on function public.zad_view_pharmacy() to authenticated;
