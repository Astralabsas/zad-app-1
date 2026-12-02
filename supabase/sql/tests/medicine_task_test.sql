-- سلسلة الدوا (20261202090000): كشف، مسؤول واحد، فتح مهمة، قبول، إنجاز بتوريد، تراجع، خصوصية. بعد المايجريشن.
-- بابا (admin)، سارة (member)، حمزة (child، مدعو من سارة)، عمو (member). غريب أدمن في عيلة تانية.
\set ON_ERROR_STOP on

insert into public.zad_users (id, country, last_lat, last_lon, last_location_at) values
  ('00000000-0000-0000-0000-0000000000a1', 'EG', 30.04567, 31.23891, now());
update public.family_members set invited_by = '00000000-0000-0000-0000-0000000000b1' where id = 'c0000000-0000-0000-0000-0000000000c1';

insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity, daily_dose_count, units_per_dose, is_private, for_person) values
  ('11000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c1', 'فنتولين', 3, 1, 1, false, null),   -- طفل: ولي الأمر
  ('11000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000c1', 'علاج خاص', 2, 1, 1, true, null),   -- خاص: مفيش
  ('11000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000b1', 'فيتامين سارة', 2, 1, 1, false, null), -- بالغ لنفسه: مفيش
  ('11000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000b1', 'ضغط ماما', 2, 1, 1, false, 'ماما'), -- بيديره لحد تاني: هو
  ('11000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000a1', 'دوا بابا', 1, 1, 1, false, null),   -- بالغ لنفسه: مفيش
  ('11000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-0000000000c1', 'مخزون كبير', 100, 1, 1, false, null), -- مش قرب يخلص
  ('11000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-0000000000d1', 'دوا العيلة التانية', 2, 1, 1, false, 'جدو'),
  ('11000000-0000-0000-0000-000000000008', '00000000-0000-0000-0000-0000000000c1', 'مضاد حيوي', 4, 2, 1, false, null);

-- ── الكشف: اللي مسؤوله واحد بس، والخاص والبالغ لنفسه برا ──
set role service_role;
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
do $$
declare v_ids text; r record;
begin
  select string_agg(item_id::text, ',' order by item_id) into v_ids from public.zad_medicine_task_candidates();
  if v_ids <> '11000000-0000-0000-0000-000000000001,11000000-0000-0000-0000-000000000004,11000000-0000-0000-0000-000000000007,11000000-0000-0000-0000-000000000008' then
    raise exception 'candidates: %', v_ids;
  end if;
  select * into r from public.zad_medicine_task_candidates() where item_id = '11000000-0000-0000-0000-000000000001';
  -- حمزة اتدعى من سارة (مش أدمن) فولي الأمر أول أدمن = بابا، والموقع بتاعه هو (٣ خانات).
  if r.responsible_member <> 'a0000000-0000-0000-0000-0000000000a1' or r.self_managed or r.person <> 'حمزة'
     or r.lat <> 30.046 or r.lon <> 31.239 or r.tz <> 'Africa/Cairo' or r.sent_today <> 0 then
    raise exception 'child medicine responsible: %', to_jsonb(r);
  end if;
  select * into r from public.zad_medicine_task_candidates() where item_id = '11000000-0000-0000-0000-000000000004';
  if r.responsible_member <> 'b0000000-0000-0000-0000-0000000000b1' or not r.self_managed or r.person <> 'ماما' then
    raise exception 'managed-for-someone responsible: %', to_jsonb(r);
  end if;
  -- مفيش دوا خاص أو بالغ لنفسه حتى لو سألنا عنه مباشرة.
  if public.zad_medicine_responsible('11000000-0000-0000-0000-000000000002') is not null
     or public.zad_medicine_responsible('11000000-0000-0000-0000-000000000003') is not null
     or public.zad_medicine_responsible('11000000-0000-0000-0000-000000000005') is not null then
    raise exception 'a private or own-use medicine got a responsible person';
  end if;
end $$;

-- ── فتح المهمة ──
do $$
declare r jsonb; v_chore uuid; v_n int;
begin
  r := public.zad_medicine_task_open('11000000-0000-0000-0000-000000000001',
    '{"days_left":3,"suggested_qty":30,"pharmacies":[{"name":"صيدلية النور","meters":250},{"name":"","meters":10},{"name":"x","meters":"bad"}]}',
    'فنتولين حمزة هيخلص بعد ٣ أيام. تحب أكلّف بابا يجيبه؟');
  if not (r ->> 'ok')::boolean or (r ->> 'duplicate')::boolean then raise exception 'open: %', r; end if;
  v_chore := (r ->> 'chore_id')::uuid;
  if (select response_status from public.family_chores where id = v_chore) <> 'pending'
     or (select assigned_to from public.family_chores where id = v_chore) <> 'a0000000-0000-0000-0000-0000000000a1'
     or (select reward_amount from public.family_chores where id = v_chore) is not null
     or (select assigned_by from public.family_chores where id = v_chore) is not null
     or (select source_kind from public.family_chores where id = v_chore) <> 'medicine_refill' then
    raise exception 'chore shape: %', (select to_jsonb(c) from public.family_chores c where id = v_chore);
  end if;
  -- الصيدليات اتنضّفت: واحدة صالحة بس.
  if jsonb_array_length((select source_meta -> 'pharmacies' from public.family_chores where id = v_chore)) <> 1
     or (select source_meta ->> 'item_name' from public.family_chores where id = v_chore) <> 'فنتولين' then
    raise exception 'meta: %', (select source_meta from public.family_chores where id = v_chore);
  end if;
  select count(*) into v_n from public.agent_actions where user_id = '00000000-0000-0000-0000-0000000000a1'
     and tool_name = 'family_chore_assign' and source = 'daily' and target_id = v_chore and status = 'applied';
  if v_n <> 1 then raise exception 'no undo handle'; end if;
  select count(*) into v_n from public.chat_messages where family_id = 'f0000000-0000-0000-0000-00000000000f'
     and sender_id = 'zad_ai' and message_type = 'CHORE_ASSIGN' and (metadata::jsonb ->> 'chore_id')::uuid = v_chore;
  if v_n <> 1 then raise exception 'no chat card message'; end if;
  -- مهمة واحدة بس لكل دوا، والكشف مابقاش بيرجّعه، وسقف اليوم اتحسب.
  r := public.zad_medicine_task_open('11000000-0000-0000-0000-000000000001', '{}', 'تاني');
  if not (r ->> 'duplicate')::boolean then raise exception 'second open: %', r; end if;
  if exists (select 1 from public.zad_medicine_task_candidates() where item_id = '11000000-0000-0000-0000-000000000001') then
    raise exception 'an open task still a candidate';
  end if;
  if (select sent_today from public.zad_medicine_task_candidates() where item_id = '11000000-0000-0000-0000-000000000008') <> 1 then
    raise exception 'sent_today not counted';
  end if;
  -- مفيش مسؤول ⇒ مفيش مهمة.
  r := public.zad_medicine_task_open('11000000-0000-0000-0000-000000000002', '{}', 'خاص');
  if r ->> 'reason' <> 'no_responsible' then raise exception 'private open: %', r; end if;
  -- دوا بيديره صاحبه لحد تاني: مقبولة على طول.
  r := public.zad_medicine_task_open('11000000-0000-0000-0000-000000000004', '{"days_left":2,"suggested_qty":60}', 'ضغط ماما');
  if (select response_status from public.family_chores where id = (r ->> 'chore_id')::uuid) <> 'accepted' then
    raise exception 'self managed should be accepted: %', r;
  end if;
  -- وعيلة تانية ليها مهمتها في عيلتها بس.
  r := public.zad_medicine_task_open('11000000-0000-0000-0000-000000000007', '{"days_left":2}', 'جدو');
  if (select family_id from public.family_chores where id = (r ->> 'chore_id')::uuid) <> 'f0000000-0000-0000-0000-0000000000a0' then
    raise exception 'wrong family';
  end if;
end $$;

-- ── الصلاحيات: العميل مايكشفش ولا يفتح، ومايكتبش مصدر مهمة ──
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  begin perform public.zad_medicine_task_candidates(); raise exception 'client read candidates';
  exception when insufficient_privilege then null; end;
  begin perform public.zad_medicine_task_open('11000000-0000-0000-0000-000000000008', '{}', 'x'); raise exception 'client opened a task';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.family_chores (family_id, assigned_to, title, source_kind, source_ref)
    values ('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'مزيفة', 'medicine_refill', gen_random_uuid());
    raise exception 'client planted a medicine task';
  exception when sqlstate '42501' then null; end;
  begin
    update public.family_chores set source_meta = '{}'::jsonb where source_kind = 'medicine_refill';
    raise exception 'client rewrote the meta';
  exception when sqlstate '42501' then null; end;
end $$;

-- ── القبول والإنجاز ──
do $$
declare r jsonb; v_chore uuid; v_item uuid := '11000000-0000-0000-0000-000000000001'; v_act uuid; v_q int;
begin
  select id into v_chore from public.family_chores where source_ref = v_item;
  -- قبل القبول مفيش إنجاز، والإقفال العام ممنوع على مهمة الدوا (لازم يتسجّل التوريد).
  r := public.zad_medicine_task_done(v_chore, 30);
  if r ->> 'reason' <> 'not_accepted' then raise exception 'done before accept: %', r; end if;
  begin perform public.zad_complete_chore(v_chore); raise exception 'generic complete of a medicine task';
  exception when sqlstate '42501' then null; end;
  r := public.zad_family_chore_respond(v_chore, true);
  if not (r ->> 'ok')::boolean then raise exception 'accept: %', r; end if;

  r := public.zad_medicine_task_done(v_chore, 0);
  if r ->> 'reason' <> 'invalid_quantity' then raise exception 'zero qty: %', r; end if;
  r := public.zad_medicine_task_done(v_chore, 30);
  if not (r ->> 'ok')::boolean or (r ->> 'added')::int <> 30 then raise exception 'done: %', r; end if;
  select remaining_quantity into v_q from public.zad_pharmacy_items where id = v_item;
  if v_q <> 33 then raise exception 'stock after refill %', v_q; end if;
  if not exists (select 1 from public.zad_pharmacy_restocks where id = v_chore and item_id = v_item and quantity = 30)
     or not (select is_completed from public.family_chores where id = v_chore) then
    raise exception 'refill not recorded';
  end if;
  -- إعادة الإرسال (outbox) مابتضيفش تاني.
  r := public.zad_medicine_task_done(v_chore, 30);
  if not (r ->> 'already')::boolean then raise exception 'replay: %', r; end if;
  if (select remaining_quantity from public.zad_pharmacy_items where id = v_item) <> 33 then raise exception 'replay added stock'; end if;

  -- التراجع: الدوا والمهمة يرجعوا.
  select id into v_act from public.agent_actions where tool_name = 'medicine_task_done' and target_id = v_chore and status = 'applied';
  if v_act is null then raise exception 'no done action'; end if;
  r := public.zad_agent_undo(v_act);
  if not (r ->> 'ok')::boolean then raise exception 'undo done: %', r; end if;
  if (select remaining_quantity from public.zad_pharmacy_items where id = v_item) <> 3
     or exists (select 1 from public.zad_pharmacy_restocks where id = v_chore)
     or (select is_completed from public.family_chores where id = v_chore)
     or (select completed_at from public.family_chores where id = v_chore) is not null then
    raise exception 'undo did not restore: %', (select to_jsonb(c) from public.family_chores c where id = v_chore);
  end if;
  -- تاني بالكمية المقترحة (٣٠).
  r := public.zad_medicine_task_done(v_chore);
  if (r ->> 'added')::int <> 30 or (select remaining_quantity from public.zad_pharmacy_items where id = v_item) <> 33 then
    raise exception 'redo with suggested qty: %', r;
  end if;
end $$;

-- ── مش بتاعتك / عيلة تانية / مش مسموح ──
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid := (select id from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000001');
  v_mine uuid := (select id from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000004');
begin
  r := public.zad_medicine_task_done(v_chore, 5);
  if r ->> 'reason' <> 'not_yours' then raise exception 'sara done on dad task: %', r; end if;
  -- سارة بتقفل مهمتها (دوا ماما) وهي صاحبة الدوا.
  r := public.zad_medicine_task_done(v_mine, 60);
  if not (r ->> 'ok')::boolean or (select remaining_quantity from public.zad_pharmacy_items where id = '11000000-0000-0000-0000-000000000004') <> 62 then
    raise exception 'self managed done: %', r;
  end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid := (select id from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000001');
begin
  r := public.zad_medicine_task_done(v_chore, 5);
  if r ->> 'reason' <> 'not_found' then raise exception 'foreign family done: %', r; end if;
end $$;
-- مسؤول مش صاحب الدوا ومش أدمن (مهمة اتحوّلت له) ⇒ مش مسموح.
reset role;
select set_config('request.jwt.claims', '{}', false);
update public.family_chores set assigned_to = 'b0000000-0000-0000-0000-0000000000b1', is_completed = false, completed_at = null, response_status = 'accepted'
 where source_ref = '11000000-0000-0000-0000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_medicine_task_done((select id from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000001'), 5);
  if r ->> 'reason' <> 'not_allowed' then raise exception 'non-admin non-owner done: %', r; end if;
  if (select remaining_quantity from public.zad_pharmacy_items where id = '11000000-0000-0000-0000-000000000001') <> 33 then
    raise exception 'a refused done touched the stock';
  end if;
end $$;

-- ── الرفض والتراجع عن الإسناد ──
reset role;
set role service_role;
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
select public.zad_medicine_task_open('11000000-0000-0000-0000-000000000008', '{"days_left":2,"suggested_qty":20}', 'مضاد حيوي حمزة');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid := (select id from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000008');
  v_act uuid;
begin
  -- ولي الأمر يرفض: بترجع لأول أدمن (هو) بحالة rejected، ومن غير ما يتغير الدوا.
  r := public.zad_family_chore_respond(v_chore, false, 'مش هلحق');
  if not (r ->> 'ok')::boolean or (select response_status from public.family_chores where id = v_chore) <> 'rejected' then
    raise exception 'reject: %', r;
  end if;
  -- الرد نهائي: مايتراجعش.
  -- (المهمة اتمسحت بالتراجع على الإسناد؟ لا: الإسناد اتجاوب عليه فمايتراجعش.)
  select id into v_act from public.agent_actions where tool_name = 'family_chore_assign' and target_id = v_chore;
  r := public.zad_agent_undo(v_act);
  if (r ->> 'ok')::boolean or r ->> 'error' <> 'chore_already_answered' then raise exception 'undo after answer: %', r; end if;
end $$;
reset role;
select set_config('request.jwt.claims', '{}', false);
-- مهمة جديدة لدوا تاني، وولي الأمر يتراجع عنها وهي pending.
update public.zad_pharmacy_items set remaining_quantity = 2 where id = '11000000-0000-0000-0000-000000000006';
delete from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000008';
set role service_role;
select set_config('request.jwt.claims', '{"role":"service_role"}', false);
select public.zad_medicine_task_open('11000000-0000-0000-0000-000000000006', '{"days_left":2}', 'مخزون');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; v_act uuid;
begin
  select id into v_act from public.agent_actions where tool_name = 'family_chore_assign' and source = 'daily'
     and target_id = (select id from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000006');
  r := public.zad_agent_undo(v_act);
  if not (r ->> 'ok')::boolean then raise exception 'undo pending proposal: %', r; end if;
  if exists (select 1 from public.family_chores where source_ref = '11000000-0000-0000-0000-000000000006') then
    raise exception 'proposal not removed';
  end if;
end $$;
reset role;
select 'medicine_task_test ok';
