-- صيانة العربية (20261204120000). بعد سلسلة commit_intent_home + car_maintenance_scaffold + المايجريشن.
-- بيثبت: الكتابة من الباب، الفاضي = مش معروف، المستحق بالتاريخ وبالكيلومتر من قراءة العميل بس، والتذكير مابيتكررش.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.add(p_key text, p_payload jsonb) returns jsonb language sql as $$
  select public.zad_commit_my_intent('maintenance.added', p_key, p_payload) $$;
create function pg_temp.upd(p_key text, p_id uuid, p_patch jsonb) returns jsonb language sql as $$
  select public.zad_commit_my_intent('maintenance.updated', p_key, jsonb_build_object('item_id', p_id, 'patch', p_patch)) $$;
create function pg_temp.car(p_name text) returns uuid language sql as $$
  select id from public.zad_maintenance_items where is_car and name = p_name $$;
create function pg_temp.task(p_car text, p_task text) returns uuid language sql as $$
  select id from public.zad_maintenance_items where car_id = pg_temp.car(p_car) and car_task = p_task $$;
-- حالة بند من الوجبة الجاهزة.
create function pg_temp.state(p_car text, p_task text) returns jsonb language sql as $$
  select t from jsonb_array_elements(public.zad_my_cars() -> 'cars') c, jsonb_array_elements(c -> 'tasks') t
   where c ->> 'name' = p_car and t ->> 'task' = p_task $$;

insert into auth.users values ('99999999-9999-9999-9999-999999999999'), ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
insert into public.zad_users (id, country) values ('99999999-9999-9999-9999-999999999999', 'SA');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"99999999-9999-9999-9999-999999999999"}', false);

-- ١) كذا عربية للحساب؛ العداد اختياري
select pg_temp.check((pg_temp.add('c:1', '{"name":"كورولا","is_car":true,"odometer_km":50000}') ->> 'ok')::boolean, 'car with reading');
select pg_temp.check((pg_temp.add('c:2', '{"name":"النترا","is_car":true}') ->> 'ok')::boolean, 'car without reading');
select pg_temp.check((select odometer_km = 50000 and odometer_date is not null and category = 'سيارة' from public.zad_maintenance_items where name = 'كورولا'), 'reading dated');
select pg_temp.check((select odometer_km is null and odometer_date is null from public.zad_maintenance_items where name = 'النترا'), 'no invented reading');

-- ٢) بند من غير أي بيانات: مفيش فترة ولا تاريخ مخترع، ومفيش حالة
select pg_temp.check((pg_temp.add('c:3', jsonb_build_object('car_id', pg_temp.car('النترا'), 'car_task', 'oil')) ->> 'ok')::boolean, 'empty task');
select pg_temp.check((select service_interval_days is null and interval_km is null and last_service_date is null and last_service_km is null and due_date is null
  from public.zad_maintenance_items where id = pg_temp.task('النترا', 'oil')), 'nothing invented');
select pg_temp.check(pg_temp.state('النترا', 'oil') ->> 'date_state' is null and pg_temp.state('النترا', 'oil') ->> 'km_state' is null, 'unknown is unknown');

-- ٣) كيلومتر من غير قراءة عداد: مفيش تنبيه
select pg_temp.check((pg_temp.add('c:4', jsonb_build_object('car_id', pg_temp.car('النترا'), 'car_task', 'tyres', 'interval_km', 40000)) ->> 'ok')::boolean, 'km without reading');
select pg_temp.check(pg_temp.state('النترا', 'tyres') ->> 'km_state' is null, 'no km state without data');

-- ٤) كيلومتر من قراءة العميل
select pg_temp.check((pg_temp.add('c:5', jsonb_build_object('car_id', pg_temp.car('كورولا'), 'car_task', 'oil', 'interval_km', 5000, 'last_service_km', 46000)) ->> 'ok')::boolean, 'oil by km');
select pg_temp.check(pg_temp.state('كورولا', 'oil') ->> 'km_state' = 'ok' and (pg_temp.state('كورولا', 'oil') ->> 'km_left')::int = 1000, '1000 km left');
select pg_temp.check((pg_temp.upd('c:6', pg_temp.car('كورولا'), '{"odometer_km":50600}') ->> 'ok')::boolean, 'new reading');
select pg_temp.check(pg_temp.state('كورولا', 'oil') ->> 'km_state' = 'soon', 'soon at 400 km');
select pg_temp.check((pg_temp.upd('c:7', pg_temp.car('كورولا'), '{"odometer_km":51000}') ->> 'ok')::boolean, 'new reading 2');
select pg_temp.check(pg_temp.state('كورولا', 'oil') ->> 'km_state' = 'overdue', 'overdue at due km');

-- ٥) بالتاريخ: تأمين ورخصة بتاريخ العميل، وزيت بالمدة
select pg_temp.check((pg_temp.add('c:8', jsonb_build_object('car_id', pg_temp.car('كورولا'), 'car_task', 'insurance', 'due_date', to_char(current_date + 10, 'YYYY-MM-DD'))) ->> 'ok')::boolean, 'insurance');
select pg_temp.check((pg_temp.add('c:9', jsonb_build_object('car_id', pg_temp.car('كورولا'), 'car_task', 'licence', 'due_date', to_char(current_date + 90, 'YYYY-MM-DD'))) ->> 'ok')::boolean, 'licence');
select pg_temp.check((pg_temp.add('c:10', jsonb_build_object('car_id', pg_temp.car('كورولا'), 'car_task', 'battery', 'service_interval_days', 30, 'last_service_date', to_char(current_date - 60, 'YYYY-MM-DD'))) ->> 'ok')::boolean, 'battery by date');
select pg_temp.check(pg_temp.state('كورولا', 'insurance') ->> 'date_state' = 'soon', 'insurance soon');
select pg_temp.check(pg_temp.state('كورولا', 'licence') ->> 'date_state' = 'ok', 'licence ok');
select pg_temp.check(pg_temp.state('كورولا', 'battery') ->> 'date_state' = 'overdue', 'battery overdue');

-- ٦) الرفض مابيكتبش
select pg_temp.check(pg_temp.add('r:1', jsonb_build_object('car_id', pg_temp.car('كورولا'), 'car_task', 'oil')) ->> 'reason' = 'car_task_exists', 'one row per task');
select pg_temp.check(pg_temp.add('r:2', jsonb_build_object('car_id', pg_temp.car('كورولا'), 'car_task', 'wipers')) ->> 'reason' = 'car_task_invalid', 'unknown task');
select pg_temp.check(pg_temp.add('r:3', jsonb_build_object('car_id', pg_temp.car('النترا'), 'car_task', 'insurance', 'interval_km', 5)) ->> 'reason' = 'car_field_invalid', 'insurance has no km');
select pg_temp.check(pg_temp.add('r:4', jsonb_build_object('car_id', pg_temp.car('النترا'), 'car_task', 'battery', 'interval_km', 0)) ->> 'reason' = 'km_invalid', 'zero interval');
select pg_temp.check(pg_temp.upd('r:5', pg_temp.car('كورولا'), '{"odometer_km":-5}') ->> 'reason' = 'km_invalid', 'negative reading');
select pg_temp.check(pg_temp.upd('r:6', pg_temp.task('كورولا', 'oil'), '{"odometer_km":5}') ->> 'reason' = 'car_field_invalid', 'reading is on the car');
select pg_temp.check((select count(*) from public.zad_maintenance_items) = 8, 'refusals wrote nothing');

-- ٧) «اتعملت» من غير عداد: العداد القديم بيتشال (مش معروف)؛ وبعداد أعلى بيبقى هو قراءة العربية
select pg_temp.check((pg_temp.upd('s:1', pg_temp.task('كورولا', 'oil'), jsonb_build_object('last_service_date', to_char(current_date, 'YYYY-MM-DD'))) ->> 'ok')::boolean, 'serviced without km');
select pg_temp.check((select last_service_km is null from public.zad_maintenance_items where id = pg_temp.task('كورولا', 'oil')), 'old km cleared');
select pg_temp.check(pg_temp.state('كورولا', 'oil') ->> 'km_state' is null, 'no km claim');
select pg_temp.check((pg_temp.upd('s:2', pg_temp.task('كورولا', 'oil'), jsonb_build_object('last_service_date', to_char(current_date, 'YYYY-MM-DD'), 'last_service_km', 52000)) ->> 'ok')::boolean, 'serviced with km');
select pg_temp.check((select odometer_km = 52000 from public.zad_maintenance_items where id = pg_temp.car('كورولا')), 'service km is the newest reading');

-- ٨) التذكير: مهمة واحدة بمفاتيح المستحق، ومابتتكررش لنفس الحالة
select public._agent_car_reminder_for_user('99999999-9999-9999-9999-999999999999');
select pg_temp.check((select count(*) = 1 from public.agent_tasks where kind = 'car_reminder'), 'one reminder');
select pg_temp.check((select position(pg_temp.task('كورولا', 'insurance')::text || ':date:soon' in task_description) > 0
  and position(pg_temp.task('كورولا', 'battery')::text || ':date:overdue' in task_description) > 0
  and position(pg_temp.task('كورولا', 'licence')::text in task_description) = 0 from public.agent_tasks), 'due ones only');
select public._agent_car_reminder_for_user('99999999-9999-9999-9999-999999999999');
update public.agent_tasks set status = 'done', created_at = now() - interval '2 days';
select public._agent_car_reminder_for_user('99999999-9999-9999-9999-999999999999');
select pg_temp.check((select count(*) = 1 from public.agent_tasks), 'same state not repeated within 7 days');
select pg_temp.upd('s:3', pg_temp.task('كورولا', 'licence'), jsonb_build_object('due_date', to_char(current_date + 3, 'YYYY-MM-DD')));
select public._agent_car_reminder_for_user('99999999-9999-9999-9999-999999999999');
select pg_temp.check((select count(*) = 2 from public.agent_tasks), 'a newly due item is said');
update public.agent_tasks set status = 'done', created_at = now() - interval '8 days';
select public._agent_car_reminder_for_user('99999999-9999-9999-9999-999999999999');
select pg_temp.check((select count(*) = 3 from public.agent_tasks), 'said again after a week');

-- ٩) حساب تاني: مايشوفش ومايضيفش على عربيتي؛ مسح العربية بياخد بنودها بس
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"}', false);
select pg_temp.check(jsonb_array_length(public.zad_my_cars() -> 'cars') = 0, 'not visible');
select pg_temp.check(pg_temp.add('o:1', jsonb_build_object('car_id', pg_temp.car('النترا'), 'car_task', 'battery')) ->> 'reason' = 'car_not_found', 'not mine');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"99999999-9999-9999-9999-999999999999"}', false);
select pg_temp.check((public.zad_commit_my_intent('maintenance.deleted', 'd:1', jsonb_build_object('item_id', pg_temp.car('كورولا'))) ->> 'ok')::boolean, 'car deleted');
select pg_temp.check((select count(*) from public.zad_maintenance_items) = 3, 'the other car and its tasks stay');
select pg_temp.check((select jsonb_array_length(payload -> 'car_tasks') = 4 from public.zad_events where client_event_id = 'd:1'), 'tasks kept in the ledger');

select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_car_state(uuid)', 'execute'), 'state by uid is server only');

select 'car_maintenance_test ok';
