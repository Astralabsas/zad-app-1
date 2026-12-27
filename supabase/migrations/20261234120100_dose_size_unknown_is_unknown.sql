-- «كام وحدة في الجرعة» الفاضية = مش معروف (20260725000000)، مش واحدة. دوا بيتاخد منه قرصين كان بيتقال عليه «١٥ يوم» وهو بيكفي ٧.
--   zad_intent_pharmacy: pharmacy.added وpharmacy.updated بيقبلوا units_per_dose (فوق صفر لحد ١٠٠)، فالعقل يقدر يسجّل رد العميل.
--   zad_view_pharmacy: days_left = null لو الجرعة مش معروفة (الموبايل بيكتب «قرب يخلص» مكانها). المستوى والعدّاد زي ما هم.
--   zad_domain_observations: بتحسب الوحدات المعروفة، ومن غيرها مابتقولش عدد أيام.
-- عتبة التذكير نفسها مااتغيرتش (الفاضي بيتعد واحدة)، فمفيش تذكير بيتأخر. خصم الجرعة برضه زي ما هو.
-- كل دالة نسخة من آخر تعريف ليها على release/one-product 728a255af.
-- الرجوع: supabase/sql/rollback/20261234120100_dose_size_unknown_is_unknown.sql

CREATE OR REPLACE FUNCTION public.zad_intent_pharmacy(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_pharmacy_items%rowtype;
  v_owner uuid;
  v_name text;
  v_times text;
  v_count int;
  v_units numeric;
  v_qty int;
  v_key text;
  v_before jsonb := '{}'::jsonb;
  v_row_id uuid;
  v_dose jsonb;
  v_at timestamptz;
  v_minutes int;
  v_snooze_before jsonb;
  c_times constant text := '^([01][0-9]|2[0-3]):[0-5][0-9](,([01][0-9]|2[0-3]):[0-5][0-9])*$';
begin
  if p_kind in ('pharmacy.item_saved', 'pharmacy.quantity_confirmed')
       or (p_kind = 'pharmacy.dose_snoozed' and public.zad_is_minor_user(p_uid)) then
    return public.zad_intent_pharmacy_client(p_uid, p_kind, p_payload, p_occurred);
  end if;
  if p_kind not in ('pharmacy.added', 'pharmacy.updated', 'pharmacy.deleted', 'pharmacy.dose_taken', 'pharmacy.dose_snoozed',
                    'pharmacy.dose_skipped') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind <> 'pharmacy.added' then
    begin
      select * into v_row from public.zad_pharmacy_items where id = (v_payload ->> 'item_id')::uuid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null or not public.zad_intent_pharmacy_can_write(p_uid, v_row.user_id)
       or (p_kind in ('pharmacy.dose_taken', 'pharmacy.dose_snoozed', 'pharmacy.dose_skipped') and v_row.user_id <> p_uid) then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  -- القيود المشتركة على الحقول (للإضافة من الـpayload، وللتعديل من الـpatch).
  v_patch := case when p_kind = 'pharmacy.added' then v_payload when p_kind = 'pharmacy.updated' then v_payload -> 'patch' end;
  if p_kind = 'pharmacy.updated' then
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('dosage', 'dose_times', 'daily_dose_count', 'units_per_dose', 'remaining_quantity', 'is_recurring', 'is_private') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
    end loop;
  end if;
  if v_patch is not null then
    v_times := nullif(btrim(coalesce(v_patch ->> 'dose_times', '')), '');
    if v_times is not null and (v_times !~ c_times or array_length(string_to_array(v_times, ','), 1) > 24) then
      return jsonb_build_object('ok', false, 'reason', 'dose_times_invalid');
    end if;
    if v_patch ? 'daily_dose_count' and v_patch -> 'daily_dose_count' <> 'null'::jsonb then
      begin
        v_count := (v_patch ->> 'daily_dose_count')::numeric::int;
      exception when others then
        v_count := null;
      end;
      if v_count is null or v_count not between 1 and 24 then
        return jsonb_build_object('ok', false, 'reason', 'dose_count_invalid');
      end if;
    end if;
    if v_patch ? 'units_per_dose' and v_patch -> 'units_per_dose' <> 'null'::jsonb then
      begin
        v_units := (v_patch ->> 'units_per_dose')::numeric;
      exception when others then
        v_units := null;
      end;
      if v_units is null or v_units <= 0 or v_units > 100 then
        return jsonb_build_object('ok', false, 'reason', 'dose_units_invalid');
      end if;
    end if;
    -- المواعيد هي العدد (العقل كان بيعمل كده، والتلفون بيقسم عليه أيام الكفاية).
    if v_times is not null then
      v_count := array_length(string_to_array(v_times, ','), 1);
    end if;
    if v_patch ? 'remaining_quantity' and v_patch -> 'remaining_quantity' <> 'null'::jsonb then
      begin
        v_qty := round((v_patch ->> 'remaining_quantity')::numeric)::int;
      exception when others then
        v_qty := null;
      end;
      if v_qty is null or v_qty not between 0 and 10000 then
        return jsonb_build_object('ok', false, 'reason', 'qty_invalid');
      end if;
    end if;
    if v_patch ? 'is_private' and jsonb_typeof(v_patch -> 'is_private') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    if v_patch ? 'is_recurring' and jsonb_typeof(v_patch -> 'is_recurring') not in ('boolean', 'null') then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    if length(coalesce(v_patch ->> 'dosage', '')) > 120 then
      return jsonb_build_object('ok', false, 'reason', 'dosage_too_long');
    end if;
  end if;

  if p_kind = 'pharmacy.added' then
    v_name := btrim(coalesce(v_payload ->> 'name', ''));
    if length(v_name) < 2 or length(v_name) > 120 then
      return jsonb_build_object('ok', false, 'reason', 'name_invalid');
    end if;
    begin
      v_owner := coalesce(nullif(v_payload ->> 'owner_id', '')::uuid, p_uid);
    exception when others then
      v_owner := null;
    end;
    if v_owner is null or not exists (select 1 from auth.users where id = v_owner)
       or not public.zad_intent_pharmacy_can_write(p_uid, v_owner) then
      return jsonb_build_object('ok', false, 'reason', 'member_not_granted');
    end if;
    insert into public.zad_pharmacy_items (user_id, name, dosage, daily_dose_count, units_per_dose, dose_times, unit, remaining_quantity,
                                           category, for_person, is_recurring, is_private)
    values (v_owner, v_name, nullif(btrim(coalesce(v_payload ->> 'dosage', '')), ''), coalesce(v_count, 1), v_units, v_times,
            coalesce(nullif(btrim(coalesce(v_payload ->> 'unit', '')), ''), 'قرص'), coalesce(v_qty, 1),
            left(coalesce(nullif(btrim(coalesce(v_payload ->> 'category', '')), ''), 'عام'), 40),
            left(nullif(btrim(coalesce(v_payload ->> 'for_person', '')), ''), 60),
            coalesce((v_payload ->> 'is_recurring')::boolean, false), coalesce((v_payload ->> 'is_private')::boolean, false))
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'owner_id', v_owner, 'after',
      (select to_jsonb(p) from public.zad_pharmacy_items p where p.id = v_row_id));
  elsif p_kind = 'pharmacy.updated' then
    for v_key in select jsonb_object_keys(v_patch) loop
      v_before := v_before || jsonb_build_object(v_key, to_jsonb(v_row) -> v_key);
    end loop;
    if v_times is not null then
      v_before := v_before || jsonb_build_object('daily_dose_count', v_row.daily_dose_count);
    end if;
    update public.zad_pharmacy_items
       set dosage = case when v_patch ? 'dosage' then nullif(btrim(coalesce(v_patch ->> 'dosage', '')), '') else dosage end,
           dose_times = case when v_patch ? 'dose_times' then v_times else dose_times end,
           daily_dose_count = coalesce(v_count, daily_dose_count),
           units_per_dose = coalesce(v_units, units_per_dose),
           remaining_quantity = coalesce(v_qty, remaining_quantity),
           is_recurring = case when v_patch ? 'is_recurring' and v_patch -> 'is_recurring' <> 'null'::jsonb
                               then (v_patch ->> 'is_recurring')::boolean else is_recurring end,
           is_private = case when v_patch ? 'is_private' then (v_patch ->> 'is_private')::boolean else is_private end
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before, 'after',
      (select to_jsonb(p) from public.zad_pharmacy_items p where p.id = v_row_id));
  elsif p_kind = 'pharmacy.deleted' then
    delete from public.zad_pharmacy_items where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  elsif p_kind = 'pharmacy.dose_snoozed' then
    -- «فكّرني بعدين»: صف تأجيل واحد لكل (العميل، الدوا، الخانة)، والكرون بيسكت عنها لحد snooze_until. الدوا بتاع العميل نفسه.
    begin
      v_at := (v_payload ->> 'scheduled_at')::timestamptz;
    exception when others then
      v_at := null;
    end;
    if v_at is null then
      return jsonb_build_object('ok', false, 'reason', 'dose_slot_invalid');
    end if;
    begin
      v_minutes := (v_payload ->> 'minutes')::numeric::int;
    exception when others then
      v_minutes := null;
    end;
    if v_minutes is null or v_minutes not between 5 and 240 then
      return jsonb_build_object('ok', false, 'reason', 'snooze_minutes_invalid');
    end if;
    select to_jsonb(s) into v_snooze_before from public.zad_dose_snoozes s
     where s.user_id = p_uid and s.item_id = v_row.id and s.scheduled_at = v_at;
    insert into public.zad_dose_snoozes (user_id, item_id, scheduled_at, snooze_until)
    values (p_uid, v_row.id, v_at, now() + make_interval(mins => v_minutes))
    on conflict (user_id, item_id, scheduled_at) do update set snooze_until = excluded.snooze_until;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_snooze_before, 'after',
      (select to_jsonb(s) from public.zad_dose_snoozes s where s.user_id = p_uid and s.item_id = v_row.id and s.scheduled_at = v_at));
  elsif p_kind = 'pharmacy.dose_skipped' then
    -- «فوّتها»: مفيش حاجة خرجت من العلبة (units = 0)، والصف بيخلي zad_enqueue_missed_doses يبطّل «فاتتك الجرعة».
    begin
      v_at := (v_payload ->> 'scheduled_at')::timestamptz;
    exception when others then
      v_at := null;
    end;
    if v_at is null then
      return jsonb_build_object('ok', false, 'reason', 'dose_slot_invalid');
    end if;
    begin
      insert into public.zad_pharmacy_doses (user_id, item_id, scheduled_at, status, units)
      values (p_uid, v_row.id, v_at, 'skipped', 0)
      returning to_jsonb(zad_pharmacy_doses.*) into v_dose;
    exception when unique_violation then
      return jsonb_build_object('ok', false, 'reason', 'dose_already_logged');
    end;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'dose_id', v_dose -> 'id', 'before', null, 'after', v_dose);
  else
    v_dose := public.zad_log_pharmacy_dose_atomic(p_uid, v_row.id, null,
      coalesce(nullif(v_payload ->> 'taken_at', '')::timestamptz, p_occurred));
    if (v_dose ->> 'ok')::boolean is not true then
      return jsonb_build_object('ok', false, 'reason', 'dose_' || coalesce(v_dose ->> 'reason', 'refused'));
    end if;
    if (v_dose ->> 'duplicate')::boolean is true then
      return jsonb_build_object('ok', false, 'reason', 'dose_already_logged');
    end if;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_row.remaining_quantity,
      'after', (v_dose -> 'remaining_quantity'), 'dose_id', v_dose -> 'dose_id',
      'shopping_added', coalesce(v_dose -> 'shopping_added', 'false'::jsonb));
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$function$;

CREATE OR REPLACE FUNCTION public.zad_view_pharmacy()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
    select p.id, p.name, p.remaining_quantity as remaining, p.is_private, p.units_per_dose > 0 as size_known,
           p.remaining_quantity / nullif(coalesce(p.daily_dose_count, 1) * coalesce(p.units_per_dose, 1), 0) as dl
      from public.zad_pharmacy_items p
     where p.user_id = v_me and (p.remaining_quantity > 0 or coalesce(p.is_recurring, false))
  ),
  leveled as (
    select r.id, r.name, r.remaining, r.is_private, case when r.size_known or r.remaining <= 0 then round(r.dl, 1) end as days_left,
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

  v_actions := v_actions || jsonb_build_array(jsonb_build_object('id', 'add_pharmacy_item', 'label', 'ضيف دوا'));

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
end $function$;

CREATE OR REPLACE FUNCTION public.zad_domain_observations(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_out JSONB := '[]'::jsonb;
  v_today DATE := current_date;
  v_bs JSONB;
  v_expected NUMERIC;
  v_spent NUMERIC;
  v_ahead_pct NUMERIC;
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() <> p_user THEN
    RAISE EXCEPTION 'not_authorized';
  END IF;

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'inventory', 'kind', 'depletion',
      'text', i.item_name || ' متوقّع يخلص خلال ' || ceil(i.quantity / c.avg_daily_qty)::int || ' يوم',
      'severity', CASE WHEN i.quantity / c.avg_daily_qty <= 3 THEN 'high' ELSE 'normal' END,
      'data', jsonb_build_object('item', i.item_name, 'quantity', i.quantity,
                                 'avg_daily_qty', round(c.avg_daily_qty::numeric, 3),
                                 'rate_known', c.rate_known)
    )), '[]'::jsonb)
    INTO v_out
    FROM zad_inventory i
    JOIN zad_consumption c ON c.user_id = i.user_id AND c.item_name = i.item_name
   WHERE i.user_id = p_user AND c.avg_daily_qty > 0 AND i.quantity > 0
     AND i.quantity / c.avg_daily_qty <= 14;

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'inventory', 'kind', 'expiry',
      'text', item_name || ' صلاحيته بتنتهي خلال ' || (ed - v_today) || ' يوم',
      'severity', CASE WHEN ed - v_today <= 3 THEN 'high' ELSE 'normal' END,
      'data', jsonb_build_object('item', item_name, 'expiry_date', ed)
    )), '[]'::jsonb)
    INTO v_out
    FROM (SELECT item_name, zad_try_date(expiry_date) AS ed
            FROM zad_inventory WHERE user_id = p_user AND expiry_date IS NOT NULL) x
   WHERE ed IS NOT NULL AND ed >= v_today AND ed - v_today <= 10;

  SELECT v_out || CASE WHEN count(*) >= 2 THEN jsonb_build_array(jsonb_build_object(
      'domain', 'inventory', 'kind', 'waste_summary',
      'text', 'الشهر ده اتهدرلك ' || count(*) || ' صنف بعد ما انتهت صلاحيته من غير ما يتاكل — آخرهم ' ||
              (array_agg(item_name order by logged_at desc))[1],
      'severity', 'low',
      'data', jsonb_build_object('count', count(*), 'items', array_agg(distinct item_name))
    )) ELSE '[]'::jsonb END
    INTO v_out
    FROM zad_waste_log
   WHERE user_id = p_user AND logged_at >= now() - interval '30 days';

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'pharmacy', 'kind', 'low_stock',
      'text', name || ' فاضل منه ' || remaining_quantity || ' ' || coalesce(unit, 'وحدة') ||
              case when units_per_dose > 0 then ' — يكفي حوالي ' || floor(remaining_quantity / (greatest(daily_dose_count, 1) * units_per_dose))::int || ' يوم'
                   else ' — قرب يخلص، ومش معروف بيكفي كام يوم' end,
      'severity', CASE WHEN remaining_quantity / (greatest(daily_dose_count, 1) * coalesce(nullif(units_per_dose, 0), 1)) <= 3 THEN 'high' ELSE 'normal' END,
      'data', jsonb_build_object('name', name, 'remaining', remaining_quantity,
                                 'daily_dose_count', daily_dose_count)
    )), '[]'::jsonb)
    INTO v_out
    FROM zad_pharmacy_items
   WHERE user_id = p_user AND remaining_quantity > 0 AND coalesce(daily_dose_count, 0) > 0
     AND remaining_quantity / (greatest(daily_dose_count, 1) * coalesce(nullif(units_per_dose, 0), 1)) <= 7;

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'subscriptions', 'kind', 'renewal',
      'text', title || ' هيتجدد خلال ' || (rd - v_today) || ' يوم بمبلغ ' || amount,
      'severity', 'normal',
      'data', jsonb_build_object('title', title, 'amount', amount, 'renewal_date', rd)
    )), '[]'::jsonb)
    INTO v_out
    FROM (SELECT title, amount, public.zad_subscription_next_renewal(renewal_date, due_day, billing_cycle, v_today) AS rd
            FROM zad_subscriptions
           WHERE user_id = p_user AND is_active AND renewal_date IS NOT NULL) x
   WHERE rd IS NOT NULL AND rd >= v_today AND rd - v_today <= 7;

  -- جديد: نفس التصنيف على ٢+ اشتراك نشط — مطابقة نص حرفية (lower+trim)، مش تخمين نوع خدمة.
  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'subscriptions', 'kind', 'possible_duplicate_category',
      'text', 'عندك ' || grp.cnt || ' اشتراكات متصنّفة "' || grp.cat || '": ' || grp.titles ||
              ' — محتاج الاتنين فعلاً؟',
      'severity', 'low',
      'data', jsonb_build_object('category', grp.cat, 'count', grp.cnt, 'titles', grp.titles_arr)
    )), '[]'::jsonb)
    INTO v_out
    FROM (
      SELECT lower(btrim(category)) AS cat, count(*) AS cnt,
             string_agg(title, '، ' order by title) AS titles,
             array_agg(title order by title) AS titles_arr
        FROM zad_subscriptions
       WHERE user_id = p_user AND is_active AND category IS NOT NULL AND btrim(category) <> ''
       GROUP BY lower(btrim(category))
      HAVING count(*) >= 2
    ) grp;

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'subscriptions', 'kind', 'possible_price_change',
      'text', s.title || ' آخر معاملة باسم قريب منه كانت بمبلغ ' || t.amount ||
              ' بدل ' || s.amount || ' المسجّل — يمكن الاشتراك غلى؟ راجعه قبل ما تتأكد.',
      'severity', 'low',
      'data', jsonb_build_object('title', s.title, 'stored_amount', s.amount, 'observed_amount', t.amount)
    )), '[]'::jsonb)
    INTO v_out
    FROM zad_subscriptions s
    JOIN LATERAL (
      SELECT amount FROM zad_transactions t2
       WHERE t2.user_id = p_user AND t2.txn_kind = 'expense'
         AND t2.merchant_name IS NOT NULL
         AND lower(btrim(t2.merchant_name)) = lower(btrim(s.title))
         AND t2.created_at >= now() - interval '45 days'
       ORDER BY t2.created_at DESC
       LIMIT 1
    ) t ON true
   WHERE s.user_id = p_user AND s.is_active
     AND s.amount > 0 AND t.amount > 0
     AND abs(t.amount - s.amount) / greatest(s.amount, t.amount) >= 0.15;

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'obligations', 'kind', 'due_soon',
      'text', title || ' استحقاقه خلال ' || (nd - v_today) || ' يوم بمبلغ ' || amount,
      'severity', CASE WHEN nd - v_today <= 3 THEN 'high' ELSE 'normal' END,
      'data', jsonb_build_object('title', title, 'amount', amount, 'due', nd)
    )), '[]'::jsonb)
    INTO v_out
    FROM (
      SELECT title, amount,
             zad_obligation_next_due(recurrence, due_day, due_date, v_today) AS nd
        FROM zad_obligations
       WHERE user_id = p_user AND active AND confirmed
    ) o
   WHERE nd IS NOT NULL AND nd >= v_today AND nd - v_today <= 7;

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'obligations', 'kind', 'possibly_unpaid',
      'text', title || ' كان استحقاقه ' || prev_due || ' (من ' || (v_today - prev_due) ||
              ' يوم) ومفيش معاملة بمبلغ قريب منه — يا إما مادفعش يا إما مااتسجّلش',
      'severity', CASE WHEN v_today - prev_due >= 5 THEN 'high' ELSE 'normal' END,
      'data', jsonb_build_object('title', title, 'amount', amount, 'due_was', prev_due)
    )), '[]'::jsonb)
    INTO v_out
    FROM (
      SELECT o.title, o.amount,
             (make_date(extract(year FROM v_today)::int, extract(month FROM v_today)::int,
                        least(o.due_day, extract(day FROM (date_trunc('month', v_today)
                             + interval '1 month - 1 day'))::int))) AS prev_due
        FROM zad_obligations o
       WHERE o.user_id = p_user AND o.active AND o.confirmed
         AND o.recurrence = 'monthly' AND o.due_day IS NOT NULL
    ) d
   WHERE prev_due <= v_today
     AND v_today - prev_due BETWEEN 2 AND 20
     AND NOT EXISTS (
       SELECT 1 FROM zad_transactions t
        WHERE t.user_id = p_user AND t.txn_kind = 'expense'
          AND abs(t.amount - d.amount) <= greatest(d.amount * 0.10, 5)
          AND t.created_at::date BETWEEN d.prev_due - 3 AND v_today
     );

  SELECT v_out || coalesce(jsonb_agg(jsonb_build_object(
      'domain', 'maintenance', 'kind', 'service_overdue',
      'text', name || ' فات على آخر صيانة ليه ' ||
              (v_today - lsd) || ' يوم (كل ' || service_interval_days || ' يوم)',
      'severity', 'normal',
      'data', jsonb_build_object('name', name, 'interval_days', service_interval_days)
    )), '[]'::jsonb)
    INTO v_out
    FROM (SELECT name, service_interval_days, zad_try_date(last_service_date) AS lsd
            FROM zad_maintenance_items
           WHERE user_id = p_user AND last_service_date IS NOT NULL
             AND coalesce(service_interval_days, 0) > 0) x
   WHERE lsd IS NOT NULL AND v_today - lsd > service_interval_days;

  SELECT v_out || CASE WHEN count(*) > 0 THEN jsonb_build_array(jsonb_build_object(
      'domain', 'shopping', 'kind', 'pending',
      'text', 'قايمة التسوق فيها ' || count(*) || ' صنف مستني' ||
              CASE WHEN sum(coalesce(estimated_price, 0)) > 0
                   THEN ' بتقدير ' || round(sum(coalesce(estimated_price, 0))::numeric, 2) ELSE '' END,
      'severity', 'low',
      'data', jsonb_build_object('count', count(*),
                                 'estimated_total', round(sum(coalesce(estimated_price, 0))::numeric, 2))
    )) ELSE '[]'::jsonb END
    INTO v_out
    FROM zad_shopping_list
   WHERE user_id = p_user AND NOT is_purchased;

  v_bs := zad_budget_state(p_user);

  IF coalesce((v_bs->>'monthly_limit')::numeric, 0) > 0
     AND coalesce((v_bs->>'cycle_length_days')::int, 0) > 0
     AND coalesce((v_bs->>'days_elapsed')::int, 0) >= 3 THEN
    v_spent := coalesce((v_bs->>'spent')::numeric, 0);
    v_expected := (v_bs->>'monthly_limit')::numeric
                  * (v_bs->>'days_elapsed')::numeric / (v_bs->>'cycle_length_days')::numeric;
    IF v_expected > 0 AND v_spent > v_expected THEN
      v_ahead_pct := round((v_spent - v_expected) / v_expected * 100, 0);
      IF v_ahead_pct >= 15 THEN
        v_out := v_out || jsonb_build_array(jsonb_build_object(
          'domain', 'budget', 'kind', 'ahead_of_pace',
          'text', 'صرفه أسرع من الجدول بـ' || v_ahead_pct || '٪ — صرف ' || round(v_spent, 0) ||
                  ' والمتوقّع لحد النهارده ' || round(v_expected, 0),
          'severity', CASE WHEN v_ahead_pct >= 40 THEN 'high' ELSE 'normal' END,
          'data', jsonb_build_object('spent', v_spent, 'expected', round(v_expected, 2),
                                     'ahead_pct', v_ahead_pct,
                                     'days_left', (v_bs->>'days_left')::int)
        ));
      END IF;
    END IF;
  END IF;

  IF coalesce((v_bs->>'monthly_limit')::numeric, 0) > 0
     AND coalesce((v_bs->>'limit_confirmed')::boolean, true) IS FALSE THEN
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'domain', 'budget', 'kind', 'limit_unconfirmed',
      'text', 'السقف الشهري (' || (v_bs->>'monthly_limit') || ') متسجّل بس العميل ماأكدهوش',
      'severity', 'low',
      'data', jsonb_build_object('monthly_limit', (v_bs->>'monthly_limit')::numeric)
    ));
  END IF;

  RETURN v_out;
END $function$;
