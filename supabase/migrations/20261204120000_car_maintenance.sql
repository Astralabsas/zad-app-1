-- صيانة العربية بالكيلومتر والتاريخ (بند ٢٢): زيت المحرك والكاوتش والبطارية والتأمين والرخصة، وكذا عربية للحساب.
-- امتداد لصيانة البيت مش نظام جنبها: العربية صف في zad_maintenance_items بـ is_car، وكل بند صف بيشاور عليها بـ car_id.
-- فالـRLS ومسح الحساب (cascade) وسلة المحذوفات وأنواع الباب (maintenance.*) زي ما هي.
--   maintenance.added    + {is_car:true, odometer_km?} | {car_id, car_task, service_interval_days?, interval_km?,
--                          last_service_date?, last_service_km?} (زيت/كاوتش/بطارية) | {car_id, car_task, due_date?} (تأمين/رخصة)
--   maintenance.updated  patch + odometer_km | interval_km | service_interval_days | last_service_km | due_date (null = مش معروف)
-- مفيش أي فترة أو تاريخ أو قراءة عداد بيتخترع: الفاضي = مش معروف ومابيطلعش منه تنبيه.
-- zad_intent_maintenance = نسخة 20261129030000 + اللي فوق. agent_proactive_scan = نسخة 20260930130000 + car_reminder.

alter table public.zad_maintenance_items
  add column if not exists is_car boolean not null default false,
  add column if not exists car_id uuid references public.zad_maintenance_items(id) on delete cascade,
  add column if not exists car_task text,
  add column if not exists odometer_km integer,
  add column if not exists odometer_date text,
  add column if not exists interval_km integer,
  add column if not exists last_service_km integer,
  add column if not exists due_date text;

alter table public.zad_maintenance_items drop constraint if exists zad_maintenance_car_shape;
alter table public.zad_maintenance_items add constraint zad_maintenance_car_shape check (
  (car_id is null) = (car_task is null)
  and not (is_car and car_id is not null)
  and (car_task is null or car_task in ('oil', 'tyres', 'battery', 'insurance', 'licence')));

create unique index if not exists zad_maintenance_car_task_uq
  on public.zad_maintenance_items (car_id, car_task) where car_id is not null;

create or replace function public.zad_intent_maintenance_km(p_text text, p_min int)
returns boolean
language sql
immutable
as $fn$
  select case when p_text ~ '^\d{1,7}$' then p_text::int between p_min and 5000000 else false end;
$fn$;

-- يوم العميل (توقيت سوقه) للحظة معينة.
create or replace function public.zad_intent_maintenance_today(p_uid uuid, p_at timestamptz)
returns text
language plpgsql
stable
set search_path = public
as $fn$
declare
  v_tz text;
begin
  select public.zad_market_timezone(u.country) into v_tz from public.zad_users u where u.id = p_uid;
  return to_char(coalesce(p_at, now()) at time zone coalesce(v_tz, 'UTC'), 'YYYY-MM-DD');
end;
$fn$;

-- عداد وقت الصيانة قراءة كتبها العميل: لو أعلى من قراءة العربية (أو مفيش) بتبقى هي القراءة، بتاريخ الصيانة لو معروف.
create or replace function public.zad_car_reading_from_service(p_task_id uuid)
returns void
language sql
set search_path = public
as $fn$
  update public.zad_maintenance_items c
     set odometer_km = t.last_service_km, odometer_date = t.last_service_date
    from public.zad_maintenance_items t
   where t.id = p_task_id and c.id = t.car_id and c.user_id = t.user_id
     and t.last_service_km is not null
     and (c.odometer_km is null or c.odometer_km < t.last_service_km);
$fn$;

create or replace function public.zad_intent_maintenance(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_maintenance_items%rowtype;
  v_row_id uuid;
  v_before jsonb := '{}'::jsonb;
  v_key text;
  v_name text;
  v_category text;
  v_cost numeric;
  v_interval numeric;
  v_purchase text;
  v_is_car boolean;
  v_task text;
  v_car public.zad_maintenance_items%rowtype;
  v_service_task boolean;
begin
  if p_kind not in ('maintenance.added', 'maintenance.updated', 'maintenance.deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('maintenance.updated', 'maintenance.deleted') then
    begin
      select * into v_row from public.zad_maintenance_items
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'maintenance.added' then
    -- العربية صف is_car، وكل بند من الخمسة صف بيشاور عليها بـ car_id. اللي العميل ماكتبوش بيفضل فاضي.
    if coalesce(jsonb_typeof(v_payload -> 'is_car'), 'null') not in ('boolean', 'null') then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    v_is_car := coalesce((v_payload ->> 'is_car')::boolean, false);
    v_task := nullif(v_payload ->> 'car_task', '');
    if v_task is not null or nullif(v_payload ->> 'car_id', '') is not null then
      if v_is_car or v_task is null or v_task not in ('oil', 'tyres', 'battery', 'insurance', 'licence') then
        return jsonb_build_object('ok', false, 'reason', 'car_task_invalid');
      end if;
      begin
        select * into v_car from public.zad_maintenance_items
         where id = (v_payload ->> 'car_id')::uuid and user_id = p_uid and is_car for update;
      exception when others then
        v_car := null;
      end;
      if v_car.id is null then
        return jsonb_build_object('ok', false, 'reason', 'car_not_found');
      end if;
      if exists (select 1 from public.zad_maintenance_items where car_id = v_car.id and car_task = v_task) then
        return jsonb_build_object('ok', false, 'reason', 'car_task_exists');
      end if;
      v_payload := v_payload || jsonb_build_object('category', 'سيارة', 'name', left(case v_task
        when 'oil' then 'زيت المحرك' when 'tyres' then 'الكاوتش' when 'battery' then 'البطارية'
        when 'insurance' then 'تأمين العربية' else 'رخصة العربية' end || ' - ' || v_car.name, 120));
    elsif v_is_car then
      v_payload := v_payload || jsonb_build_object('category', 'سيارة');
    end if;
    v_service_task := v_task in ('oil', 'tyres', 'battery');
    -- كل حقل مسموح لنوع واحد من الصفوف.
    if (nullif(v_payload ->> 'odometer_km', '') is not null and not v_is_car)
       or ((nullif(v_payload ->> 'interval_km', '') is not null or nullif(v_payload ->> 'last_service_km', '') is not null)
           and v_service_task is not true)
       or (nullif(v_payload ->> 'last_service_date', '') is not null and v_service_task is not true)
       or (nullif(v_payload ->> 'due_date', '') is not null and (v_task is null or v_service_task))
       or (v_task in ('insurance', 'licence') and nullif(v_payload ->> 'service_interval_days', '') is not null) then
      return jsonb_build_object('ok', false, 'reason', 'car_field_invalid');
    end if;
    foreach v_key in array array['odometer_km', 'last_service_km', 'interval_km'] loop
      if nullif(v_payload ->> v_key, '') is not null
         and not public.zad_intent_maintenance_km(v_payload ->> v_key, case when v_key = 'interval_km' then 1 else 0 end) then
        return jsonb_build_object('ok', false, 'reason', 'km_invalid');
      end if;
    end loop;
    foreach v_key in array array['last_service_date', 'due_date'] loop
      if nullif(v_payload ->> v_key, '') is not null and not public.zad_intent_maintenance_date(v_payload ->> v_key) then
        return jsonb_build_object('ok', false, 'reason', 'day_invalid');
      end if;
    end loop;
    v_name := btrim(coalesce(v_payload ->> 'name', ''));
    v_category := coalesce(nullif(btrim(coalesce(v_payload ->> 'category', '')), ''), 'عام');
    if length(v_name) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'device_name_invalid');
    elsif length(v_category) > 60 then
      return jsonb_build_object('ok', false, 'reason', 'device_category_invalid');
    end if;
    v_purchase := nullif(v_payload ->> 'purchase_date', '');
    if v_purchase is not null and not public.zad_intent_maintenance_date(v_purchase) then
      return jsonb_build_object('ok', false, 'reason', 'day_invalid');
    end if;
    if nullif(v_payload ->> 'warranty_expiry_date', '') is not null
       and not public.zad_intent_maintenance_date(v_payload ->> 'warranty_expiry_date') then
      return jsonb_build_object('ok', false, 'reason', 'day_invalid');
    end if;
    begin
      v_interval := (v_payload ->> 'service_interval_days')::numeric;
      v_cost := coalesce((v_payload ->> 'estimated_cost')::numeric, 0);
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end;
    if v_interval is not null and (v_interval <= 0 or v_interval <> trunc(v_interval) or v_interval > 36500) then
      return jsonb_build_object('ok', false, 'reason', 'interval_invalid');
    elsif v_cost < 0 or v_cost > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'cost_invalid');
    end if;
    insert into public.zad_maintenance_items (user_id, name, category, purchase_date, warranty_expiry_date, service_interval_days,
      estimated_cost, is_car, car_id, car_task, odometer_km, odometer_date, interval_km, last_service_date, last_service_km, due_date)
    values (p_uid, v_name, v_category, v_purchase, nullif(v_payload ->> 'warranty_expiry_date', ''), v_interval::int,
      v_cost, v_is_car, v_car.id, v_task, nullif(v_payload ->> 'odometer_km', '')::int,
      case when nullif(v_payload ->> 'odometer_km', '') is not null then public.zad_intent_maintenance_today(p_uid, p_occurred) end,
      nullif(v_payload ->> 'interval_km', '')::int, nullif(v_payload ->> 'last_service_date', ''),
      nullif(v_payload ->> 'last_service_km', '')::int, nullif(v_payload ->> 'due_date', ''))
    returning id into v_row_id;
    perform public.zad_car_reading_from_service(v_row_id);
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(m) from public.zad_maintenance_items m where m.id = v_row_id));
  elsif p_kind = 'maintenance.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    v_service_task := coalesce(v_row.car_task in ('oil', 'tyres', 'battery'), false);
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('last_service_date', 'warranty_expiry_date', 'odometer_km', 'interval_km', 'last_service_km',
                       'service_interval_days', 'due_date') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
      if (v_key = 'odometer_km' and not v_row.is_car)
         or (v_key in ('interval_km', 'last_service_km', 'service_interval_days') and not v_service_task)
         or (v_key = 'due_date' and (v_row.car_task is null or v_service_task)) then
        return jsonb_build_object('ok', false, 'reason', 'car_field_invalid');
      end if;
      -- null = «مش معروف»: مسموح لحقول العربية بس. التاريخين القدام فاضل شرطهم زي ما هو لباقي الأجهزة.
      if jsonb_typeof(v_patch -> v_key) = 'null' and (v_key <> 'warranty_expiry_date')
         and (v_key <> 'last_service_date' or v_service_task) then
        null;
      elsif v_key in ('last_service_date', 'warranty_expiry_date', 'due_date') then
        if jsonb_typeof(v_patch -> v_key) <> 'string' or not public.zad_intent_maintenance_date(v_patch ->> v_key) then
          return jsonb_build_object('ok', false, 'reason', 'day_invalid');
        end if;
      elsif jsonb_typeof(v_patch -> v_key) <> 'number' then
        return jsonb_build_object('ok', false, 'reason', case when v_key = 'service_interval_days' then 'interval_invalid' else 'km_invalid' end);
      elsif v_key = 'service_interval_days' then
        v_interval := (v_patch ->> v_key)::numeric;
        if v_interval <= 0 or v_interval <> trunc(v_interval) or v_interval > 36500 then
          return jsonb_build_object('ok', false, 'reason', 'interval_invalid');
        end if;
      elsif not public.zad_intent_maintenance_km(v_patch ->> v_key, case when v_key = 'interval_km' then 1 else 0 end) then
        return jsonb_build_object('ok', false, 'reason', 'km_invalid');
      end if;
      v_before := v_before || jsonb_build_object(v_key, to_jsonb(v_row) -> v_key);
    end loop;
    -- صيانة جديدة من غير عداد (من الشات مثلاً): عداد الصيانة اللي قبلها مابيخصهاش.
    if v_service_task and v_patch ? 'last_service_date' and not v_patch ? 'last_service_km'
       and (v_patch ->> 'last_service_date') is distinct from v_row.last_service_date then
      v_patch := v_patch || '{"last_service_km": null}'::jsonb;
      v_before := v_before || jsonb_build_object('last_service_km', v_row.last_service_km);
    end if;
    if v_patch ? 'odometer_km' then
      v_before := v_before || jsonb_build_object('odometer_date', v_row.odometer_date);
    end if;
    update public.zad_maintenance_items
       set last_service_date = case when v_patch ? 'last_service_date' then v_patch ->> 'last_service_date' else last_service_date end,
           warranty_expiry_date = case when v_patch ? 'warranty_expiry_date' then v_patch ->> 'warranty_expiry_date' else warranty_expiry_date end,
           odometer_km = case when v_patch ? 'odometer_km' then (v_patch ->> 'odometer_km')::int else odometer_km end,
           odometer_date = case when not v_patch ? 'odometer_km' then odometer_date
                                when (v_patch ->> 'odometer_km') is null then null
                                else public.zad_intent_maintenance_today(p_uid, p_occurred) end,
           interval_km = case when v_patch ? 'interval_km' then (v_patch ->> 'interval_km')::int else interval_km end,
           last_service_km = case when v_patch ? 'last_service_km' then (v_patch ->> 'last_service_km')::int else last_service_km end,
           service_interval_days = case when v_patch ? 'service_interval_days' then (v_patch ->> 'service_interval_days')::numeric::int else service_interval_days end,
           due_date = case when v_patch ? 'due_date' then v_patch ->> 'due_date' else due_date end
     where id = v_row.id;
    if v_patch ? 'last_service_km' then
      perform public.zad_car_reading_from_service(v_row.id);
    end if;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', (select to_jsonb(m) from public.zad_maintenance_items m where m.id = v_row_id));
  else
    -- بنود العربية بتتمسح معاها (cascade)؛ نسختها بتفضل في الدفتر.
    if v_row.is_car then
      v_payload := v_payload || jsonb_build_object('car_tasks',
        (select coalesce(jsonb_agg(to_jsonb(m)), '[]'::jsonb) from public.zad_maintenance_items m where m.car_id = v_row.id));
    end if;
    delete from public.zad_maintenance_items where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;


revoke all on function public.zad_intent_maintenance(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;
revoke all on function public.zad_intent_maintenance_km(text, int) from public, anon, authenticated, service_role;
revoke all on function public.zad_intent_maintenance_today(uuid, timestamptz) from public, anon, authenticated, service_role;
revoke all on function public.zad_car_reading_from_service(uuid) from public, anon, authenticated, service_role;

-- الوجبة الجاهزة للشاشة وللتذكير: العربيات وبنودها والمستحق محسوب هنا بس.
--   بالتاريخ: due_date (تأمين/رخصة) أو آخر صيانة + المدة. soon = خلال ١٤ يوم.
--   بالكيلومتر: عداد آخر صيانة + المسافة − آخر قراءة كتبها العميل. soon = فاضل ٥٠٠ كم أو أقل.
--   أي طرف فاضي ⇒ null، مش صفر ومش تقدير.
create or replace function public.zad_car_state(p_uid uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $fn$
declare
  v_today date := public.zad_intent_maintenance_today(p_uid, now())::date;
begin
  return jsonb_build_object('today', v_today, 'cars', coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', c.id, 'name', c.name, 'odometer_km', c.odometer_km, 'odometer_date', c.odometer_date,
             'tasks', coalesce((
               select jsonb_agg(jsonb_build_object(
                        'id', t.id, 'task', t.car_task,
                        'service_interval_days', t.service_interval_days, 'interval_km', t.interval_km,
                        'last_service_date', t.last_service_date, 'last_service_km', t.last_service_km,
                        'due_date', d.due, 'days_left', d.due - v_today,
                        'date_state', case when d.due is null then null when d.due < v_today then 'overdue'
                                           when d.due - v_today <= 14 then 'soon' else 'ok' end,
                        'due_km', k.due_km, 'km_left', k.due_km - c.odometer_km,
                        'km_state', case when k.due_km - c.odometer_km is null then null
                                         when k.due_km <= c.odometer_km then 'overdue'
                                         when k.due_km - c.odometer_km <= 500 then 'soon' else 'ok' end)
                      order by array_position(array['oil', 'tyres', 'battery', 'insurance', 'licence'], t.car_task))
                 from public.zad_maintenance_items t
                 cross join lateral (select case
                        when t.car_task in ('insurance', 'licence') then t.due_date::date
                        else t.last_service_date::date + t.service_interval_days end as due) d
                 cross join lateral (select t.last_service_km + t.interval_km as due_km) k
                where t.car_id = c.id and t.user_id = p_uid), '[]'::jsonb))
           order by c.created_at, c.id)
      from public.zad_maintenance_items c
     where c.user_id = p_uid and c.is_car), '[]'::jsonb));
end;
$fn$;

revoke all on function public.zad_car_state(uuid) from public, anon, authenticated;
grant execute on function public.zad_car_state(uuid) to service_role;

create or replace function public.zad_my_cars()
returns jsonb
language sql
stable
security definer
set search_path = public
as $fn$
  select public.zad_car_state(auth.uid()) where auth.uid() is not null;
$fn$;

revoke all on function public.zad_my_cars() from public, anon;
grant execute on function public.zad_my_cars() to authenticated;

-- التذكير: مهمة car_reminder بيبعتها منفّذ المهام (ساعات الهدوء والمسافة والسقف والكتم زي أي مبادرة)، والرسالة
-- بتتكتب وقت الإرسال من zad_car_state. الوصف مفاتيح «بند:حالة» عشان نفس الحالة ماتتقالش مرتين في ٧ أيام؛
-- بند جديد استحق (أو اتحول من «قرب» لـ«فات») بيطلع من غير ما يستنى.
create or replace function public._agent_car_reminder_for_user(p_user uuid)
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_keys text[];
begin
  if not exists (select 1 from public.zad_maintenance_items where user_id = p_user and car_id is not null) then
    return;
  end if;
  if exists (select 1 from public.agent_tasks t where t.user_id = p_user and t.kind = 'car_reminder'
              and (t.status = 'pending' or (t.created_at > now() - interval '20 hours'))) then
    return;
  end if;

  select array_agg(x.key order by x.key) into v_keys
    from jsonb_array_elements(public.zad_car_state(p_user) -> 'cars') car
    cross join lateral jsonb_array_elements(car -> 'tasks') task
    cross join lateral (values
      (case when task ->> 'date_state' in ('soon', 'overdue') then (task ->> 'id') || ':date:' || (task ->> 'date_state') end),
      (case when task ->> 'km_state' in ('soon', 'overdue') then (task ->> 'id') || ':km:' || (task ->> 'km_state') end)
    ) x(key)
   where x.key is not null;

  if v_keys is null then
    return;
  end if;

  if not exists (
    select 1 from unnest(v_keys) k
     where not exists (select 1 from public.agent_tasks t
                        where t.user_id = p_user and t.kind = 'car_reminder' and t.status = 'done'
                          and t.created_at > now() - interval '7 days'
                          and position(k in t.task_description) > 0)) then
    return;
  end if;

  insert into public.agent_tasks (user_id, kind, task_description, scheduled_for)
  values (p_user, 'car_reminder', array_to_string(v_keys, ' '), now());
end;
$fn$;

revoke all on function public._agent_car_reminder_for_user(uuid) from public, anon, authenticated;

create or replace function public._agent_proactive_kind_label(p_kind text)
returns text
language sql
immutable
set search_path to 'public'
as $$
  select case p_kind
    when 'home_weekly_digest' then 'ملخص البيت'
    when 'spend_forecast'     then 'توقّع مصروف الأسبوع'
    when 'spending_ahead'     then 'الصرف أسرع من الميزانية'
    when 'med_followup'       then 'متابعة الدوا'
    when 'bill_reminder'      then 'تذكير الفواتير'
    when 'warranty_reminder'  then 'تذكير الضمان'
    when 'listener_gap_alert' then 'وقوف إشعارات البنك'
    when 'goal_review'        then 'متابعة الهدف'
    when 'store_arrival'      then 'قايمة النواقص جنب المحلات'
    when 'pet_call'           then 'نداء زادو'
    when 'memory_check'       then 'سؤال عن حاجة فاكرها'
    when 'restock_link'       then 'لينك شرا اللي خلص'
    when 'predicted_shortage' then 'حاجات هتخلص قريب'
    when 'habit_budget'       then 'العادة قصاد الميزانية'
    when 'habit_trial'        then 'تجربة عادة'
    when 'habit_trial_result' then 'نتيجة تجربة العادة'
    when 'car_reminder'       then 'تذكير العربية'
    else p_kind
  end;
$$;

-- الماسح: نفس نسخة 20260930130000، والفرق الوحيد car_reminder في v_stages.
create or replace function public.agent_proactive_scan()
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $fn$
declare
  v_user uuid;
  v_has_limit boolean;
  v_cost_pct int := public.agent_brain_cost_guard();
  v_stages text[];
  v_stage text;
  v_scanned int := 0;
  v_failed int := 0;             -- عدد (مستخدم × دالة) اللي فشلت
  v_failed_users uuid[] := '{}';
  v_errors jsonb := '[]'::jsonb; -- أول ٥ أخطاء بس، عشان الرد والجدول مايتضخّموش
  v_orphans int;
  v_suppressed int := 0;         -- مراحل اتخطّت لأن العميل رفض النوع ده (zad_memory)
  v_result jsonb;
  v_first_today boolean;
  v_admin record;
  v_body text;
begin
  -- حسابات حقيقية بس. `zad_users` مالوش FK على `auth.users`، وفيه صفوف يتيمة (٢ من ٦
  -- يوم 2026-09-13 — مش من `delete-account` اللي بيمسح zad_users الأول، غالبًا حسابات
  -- اتمسحت من الداشبورد). `agent_tasks.user_id` عليه FK على auth.users، فأي دالة مساعدة
  -- بتحاول تكتب مهمة ليتيم بتقع بـ23503. التجربة الجافة للميجريشن دي هي اللي كشفت ده:
  -- `home_weekly_digest` كان بيقع كل ساعة من زمان، والـ`when others then return;` كان
  -- بيبلعه. اليتامى بيتعدّوا في النتيجة (`skipped_orphans`) بدل ما يتفحصوا أو يتمسحوا —
  -- مسح بيانات مستخدم قرار مش شغل ماسح.
  select count(*) into v_orphans
  from public.zad_users u
  where not exists (select 1 from auth.users a where a.id = u.id);

  for v_user, v_has_limit in
    select u.id,
           (u.limit_confirmed_at is not null and coalesce(u.monthly_limit, 0) > 0)
    from public.zad_users u
    join auth.users a on a.id = u.id
  loop
    v_scanned := v_scanned + 1;

    v_stages := array['bill_reminder', 'warranty_reminder', 'listener_gap_alert', 'spend_forecast', 'habit_budget', 'predicted_shortage', 'car_reminder'];
    if v_has_limit then
      v_stages := array['spending_ahead'] || v_stages;
    end if;
    if v_cost_pct < 95 then
      v_stages := v_stages || array['home_weekly_digest'];
    end if;

    foreach v_stage in array v_stages loop
      -- العميل رفض النوع ده من تليجرام ولسه جوه مدة الكتم — مابنبعتهوش تاني.
      if public._agent_proactive_suppressed(v_user, v_stage) then
        v_suppressed := v_suppressed + 1;
        continue;
      end if;
      begin
        -- %I على قايمة ثابتة فوق، مش مدخل خارجي.
        execute format('select public.%I($1)', '_agent_' || v_stage || '_for_user') using v_user;
      exception when others then
        v_failed := v_failed + 1;
        if not v_user = any(v_failed_users) then
          v_failed_users := v_failed_users || v_user;
        end if;
        if jsonb_array_length(v_errors) < 5 then
          v_errors := v_errors || jsonb_build_object(
            'stage', v_stage, 'sqlstate', sqlstate, 'error', left(sqlerrm, 200));
        end if;
        raise warning 'agent_proactive_scan: % for user % failed: % (%)', v_stage, v_user, sqlerrm, sqlstate;
      end;
    end loop;
  end loop;

  if v_cost_pct < 95 then
    for v_user in
      select distinct p.user_id from public.zad_pharmacy_items p
      join auth.users a on a.id = p.user_id
      where coalesce(p.is_recurring, false) is true
    loop
      if public._agent_proactive_suppressed(v_user, 'med_followup') then
        v_suppressed := v_suppressed + 1;
        continue;
      end if;
      begin
        perform public._agent_med_followup_for_user(v_user);
      exception when others then
        v_failed := v_failed + 1;
        if not v_user = any(v_failed_users) then
          v_failed_users := v_failed_users || v_user;
        end if;
        if jsonb_array_length(v_errors) < 5 then
          v_errors := v_errors || jsonb_build_object(
            'stage', 'med_followup', 'sqlstate', sqlstate, 'error', left(sqlerrm, 200));
        end if;
        raise warning 'agent_proactive_scan: med_followup for user % failed: % (%)', v_user, sqlerrm, sqlstate;
      end;
    end loop;
  end if;

  v_result := jsonb_build_object(
    'scanned', v_scanned,
    'failed', v_failed,
    'failed_users', coalesce(array_length(v_failed_users, 1), 0),
    'cost_pct', v_cost_pct,
    'skipped_orphans', v_orphans,
    'suppressed', v_suppressed,
    'errors', v_errors
  );

  raise log 'agent_proactive_scan: %', v_result;

  if v_failed > 0 then
    -- صف واحد لكل يوم؛ الأرقام بتتحدّث بآخر فحص. `xmax = 0` = الصف اتدرج دلوقتي
    -- (مش اتحدّث)، فالتنبيه بيتبعت مرة واحدة في اليوم مش كل ساعة.
    insert into public.zad_brain_health_alerts (alert_date, kind, total_runs, bad_runs, bad_pct, top_error)
    values (
      current_date,
      'proactive_scan_failure',
      v_scanned,
      coalesce(array_length(v_failed_users, 1), 0),
      round(coalesce(array_length(v_failed_users, 1), 0)::numeric * 100 / greatest(v_scanned, 1)),
      left((v_errors -> 0 ->> 'stage') || ': ' || (v_errors -> 0 ->> 'error'), 200)
    )
    on conflict (alert_date, kind) do update
      set total_runs = excluded.total_runs,
          bad_runs   = excluded.bad_runs,
          bad_pct    = excluded.bad_pct,
          top_error  = excluded.top_error
    returning (xmax = 0) into v_first_today;

    if v_first_today then
      v_body := 'الماسح الاستباقي: ' || v_failed || ' فشل عند '
                || coalesce(array_length(v_failed_users, 1), 0) || ' من ' || v_scanned
                || ' حساب. ده معناه إن تنبيهات ماتبعتتش.'
                || coalesce(E'\n\nأول خطأ:\n' || (v_errors -> 0 ->> 'stage') || ' — '
                            || (v_errors -> 0 ->> 'error'), '');

      for v_admin in
        select b.user_id from public.dashboard_admins a
        join public.telegram_bindings b on b.user_id = a.user_id and b.bound_at is not null
      loop
        perform net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=realtime_push',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'X-Realtime-Push-Secret', public.zad_cron_secret('zad_realtime_push_secret')
          ),
          body := jsonb_build_object('user_id', v_admin.user_id,
                                     'title', '🚨 الماسح الاستباقي', 'body', v_body),
          timeout_milliseconds := 15000
        );
      end loop;
    end if;
  end if;

  return v_result;
end;
$fn$;
