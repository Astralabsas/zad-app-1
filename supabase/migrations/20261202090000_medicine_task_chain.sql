-- سلسلة الفعل التجريبية: الدوا ← مهمة لمسؤول واحد ← الصيدلية ← تسجيل التوريد (E27c فوق E10 وE15).
--
-- القرارات (كلها في السيرفر، Dart بيعرض بس):
--   * الكشف: zad_medicine_task_candidates (قراية، service_role) بتجيب الدوا اللي قرّب يخلص (نفس مرشّح E10: ≤ ٥ أيام جرعات)
--     ومعاه المسؤول عنه. القرار النهائي (medicineRunOut + الميزانية + ساعات الهدوء) في zad-pharmacy-shortage/medicineTasks.ts.
--   * مسؤول واحد لكل دوا (zad_medicine_responsible): دوا الطفل/القاصر ← ولي الأمر (اللي دعاه لو أدمن، وإلا أول أدمن). دوا بالغ
--     بيديره صاحب الحساب لحد تاني (for_person) ← صاحب الحساب نفسه. دوا بالغ لنفسه، ودوا is_private ← مفيش مهمة أبداً (الإشعار
--     الشخصي بتاع E10 بيكفي، والتفاصيل ماتتعرضش على العيلة).
--   * zad_medicine_task_open (service_role): بتفتح مهمة واحدة مفتوحة لكل دوا (فهرس فريد): family_chores بـsource_kind =
--     'medicine_refill' وsource_meta (اسم الدوا، الأيام، الكمية المقترحة، أقرب صيدليات من E10). الحالة pending للولي (قبول/رفض
--     بضغطة بـzad_family_chore_respond الموجود: الرفض بيرجّعها لأول أدمن)، وaccepted على طول لو المسؤول صاحب الدوا نفسه.
--     بتتسجّل في agent_actions باسم المسؤول (tool = family_chore_assign) فـzad_agent_undo بيمسحها طول ما لسه pending، وبتتكتب
--     رسالة CHORE_ASSIGN من «zad_ai» في شات العيلة (نفس كارت E27c). مفيش فلوس: reward_amount = null.
--   * zad_medicine_task_done (authenticated): المسؤول (المقبول) بيقفل المهمة ويسجّل التوريد. صف zad_pharmacy_restocks id = id المهمة
--     (فالإعادة من الـoutbox مابتضيفش مرتين). مسموح للمسؤول لو هو صاحب الدوا أو أدمن في نفس عيلة صاحبه. بتتسجّل medicine_task_done
--     في agent_actions، وzad_agent_undo (النسخة تحت) بيرجّع المهمة مفتوحة والكمية زي ما كانت.
--   * إقفال المهمة بالطريق العام (zad_complete_chore) ممنوع على مهام الدوا: التوريد لازم يتسجّل.
--   * source_kind/source_ref/source_meta من السيرفر بس (تريجر)، وfamily_chores دخلت supabase_realtime (التطبيق بيسمعها بالـfamily_id).

alter table public.family_chores add column if not exists source_kind text;
alter table public.family_chores add column if not exists source_ref uuid;
alter table public.family_chores add column if not exists source_meta jsonb;
alter table public.family_chores drop constraint if exists family_chores_source_kind_check;
alter table public.family_chores add constraint family_chores_source_kind_check
  check (source_kind is null or source_kind in ('medicine_refill'));
create unique index if not exists family_chores_one_open_medicine_task
  on public.family_chores (source_ref) where source_kind = 'medicine_refill' and not is_completed;

-- ── تريجر: مصدر المهمة من السيرفر بس، وإقفال مهمة الدوا من zad_medicine_task_done بس ─────────────────
create or replace function public.zad_family_chores_source_guard()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or coalesce(current_setting('zad.medicine_task', true), '') = 'on' then return new; end if;
  if tg_op = 'INSERT' then
    if new.source_kind is not null or new.source_ref is not null or new.source_meta is not null then
      raise exception 'source_is_server_only' using errcode = '42501';
    end if;
    return new;
  end if;
  if new.source_kind is distinct from old.source_kind
     or new.source_ref is distinct from old.source_ref
     or new.source_meta is distinct from old.source_meta then
    raise exception 'source_is_server_only' using errcode = '42501';
  end if;
  if old.source_kind = 'medicine_refill' and new.is_completed and not old.is_completed then
    raise exception 'use_medicine_task_done' using errcode = '42501';
  end if;
  return new;
end;
$$;
drop trigger if exists family_chores_source_guard on public.family_chores;
create trigger family_chores_source_guard
  before insert or update on public.family_chores
  for each row execute function public.zad_family_chores_source_guard();

-- ── المسؤول عن الدوا (واحد) ─────────────────────────────────────────────────────────────────
-- null = مفيش مهمة لعيلة الدوا ده. بترجّع {family_id, owner_id, subject_member, responsible_member, responsible_user, self_managed, person}.
create or replace function public.zad_medicine_responsible(p_item uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_item public.zad_pharmacy_items%rowtype;
  v_owner public.family_members%rowtype;
  v_subject public.family_members%rowtype;
  v_resp public.family_members%rowtype;
  v_minor boolean;
  v_self boolean := false;
begin
  select * into v_item from public.zad_pharmacy_items where id = p_item;
  if not found or coalesce(v_item.is_private, false) then return null; end if;
  select * into v_owner from public.family_members where user_id = v_item.user_id order by created_at, id limit 1;
  if not found then return null; end if;
  v_subject := v_owner;
  if v_item.family_member_id is not null then
    select * into v_subject from public.family_members where id = v_item.family_member_id and family_id = v_owner.family_id;
    if not found then v_subject := v_owner; end if;
  end if;
  v_minor := v_subject.role = 'child' or v_subject.member_kind = 'child' or public.zad_is_minor_user(v_subject.user_id);

  if v_minor then
    -- ولي الأمر: اللي دعاه لو أدمن، وإلا أول أدمن (مش القاصر نفسه).
    select * into v_resp from public.family_members
     where family_id = v_subject.family_id and role = 'admin' and id <> v_subject.id
       and user_id is not distinct from v_subject.invited_by and not public.zad_is_minor_user(user_id)
     order by created_at, id limit 1;
    if not found then
      select * into v_resp from public.family_members
       where family_id = v_subject.family_id and role = 'admin' and id <> v_subject.id and not public.zad_is_minor_user(user_id)
       order by created_at, id limit 1;
    end if;
    if not found then return null; end if;
  elsif nullif(btrim(coalesce(v_item.for_person, '')), '') is not null and v_subject.id = v_owner.id then
    -- صاحب الحساب بيدير دوا لحد تاني: هو المسؤول.
    v_resp := v_owner;
    v_self := true;
  else
    return null;
  end if;

  return jsonb_build_object(
    'family_id', v_resp.family_id, 'owner_id', v_item.user_id, 'subject_member', v_subject.id,
    'responsible_member', v_resp.id, 'responsible_user', v_resp.user_id, 'self_managed', v_self,
    'person', coalesce(nullif(btrim(coalesce(v_item.for_person, '')), ''), v_subject.alias));
end;
$$;

-- ── الكشف (service_role) ────────────────────────────────────────────────────────────────────
-- مرشّح أولي: رصيد ≤ ٥ أيام جرعات (زي zad_pharmacy_shortage_candidates)، من غير مهمة مفتوحة، ومن غير مهمة اتقفلت في آخر ٣ أيام.
-- sent_today = مهام دوا اتفتحت للمسؤول ده آخر ٢٠ ساعة (سقف الإزعاج في TS). الموقع للمسؤول (مش للدوا)، فريش ١٤ يوم، ٣ خانات.
create or replace function public.zad_medicine_task_candidates(p_limit integer default 200)
returns table (
  item_id uuid, item_name text, remaining_quantity integer, daily_dose_count integer, units_per_dose numeric,
  family_id uuid, responsible_member uuid, responsible_user uuid, self_managed boolean, person text,
  tz text, sleep_bed text, sleep_wake text, sent_today integer, lat numeric, lon numeric)
language plpgsql stable security definer set search_path = public as $$
begin
  return query
  select i.id, left(btrim(i.name), 80), i.remaining_quantity, i.daily_dose_count, i.units_per_dose,
         (r.j ->> 'family_id')::uuid, (r.j ->> 'responsible_member')::uuid, (r.j ->> 'responsible_user')::uuid,
         (r.j ->> 'self_managed')::boolean, left(r.j ->> 'person', 60),
         case when u.country is null then 'UTC' else public.zad_market_timezone(u.country) end,
         u.sleep_bed::text, u.sleep_wake::text,
         (select count(*)::int from public.agent_actions a
           where a.user_id = (r.j ->> 'responsible_user')::uuid and a.tool_name = 'family_chore_assign' and a.source = 'daily'
             and a.created_at > now() - interval '20 hours'),
         case when u.last_lat is not null and u.last_lon is not null and u.last_location_at > now() - interval '14 days'
              then round(u.last_lat::numeric, 3) end,
         case when u.last_lat is not null and u.last_lon is not null and u.last_location_at > now() - interval '14 days'
              then round(u.last_lon::numeric, 3) end
    from public.zad_pharmacy_items i
    cross join lateral (select public.zad_medicine_responsible(i.id) as j) r
    left join public.zad_users u on u.id = (r.j ->> 'responsible_user')::uuid
   where r.j is not null
     and i.remaining_quantity is not null and i.daily_dose_count > 0
     and i.remaining_quantity <= i.daily_dose_count * coalesce(nullif(i.units_per_dose, 0), 1) * 5
     and not exists (select 1 from public.family_chores c where c.source_kind = 'medicine_refill' and c.source_ref = i.id
                      and (not c.is_completed or c.completed_at > now() - interval '3 days'))
   order by i.id
   limit least(greatest(coalesce(p_limit, 200), 1), 1000);
end;
$$;

-- ── فتح المهمة (service_role) ───────────────────────────────────────────────────────────────
-- p_meta: {days_left, suggested_qty, pharmacies:[{name, meters}]} من TS (الصيدليات من E10 بس، لا مصدر جديد). النص من TS (كلام زادو).
create or replace function public.zad_medicine_task_open(p_item uuid, p_meta jsonb, p_message text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_who jsonb := public.zad_medicine_responsible(p_item);
  v_item public.zad_pharmacy_items%rowtype;
  v_chore public.family_chores%rowtype;
  v_meta jsonb;
  v_qty integer;
  v_places jsonb := '[]'::jsonb;
  v_self boolean;
  v_msg text := left(btrim(coalesce(p_message, '')), 400);
begin
  if coalesce(auth.role(), '') <> 'service_role' and auth.uid() is not null then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if v_who is null then return jsonb_build_object('ok', false, 'reason', 'no_responsible'); end if;
  select * into v_item from public.zad_pharmacy_items where id = p_item;
  if exists (select 1 from public.family_chores where source_kind = 'medicine_refill' and source_ref = p_item and not is_completed) then
    return jsonb_build_object('ok', true, 'duplicate', true);
  end if;
  v_qty := least(greatest(coalesce((p_meta ->> 'suggested_qty')::integer, 30), 1), 10000);
  if jsonb_typeof(p_meta -> 'pharmacies') = 'array' then
    select coalesce(jsonb_agg(jsonb_build_object('name', left(e ->> 'name', 80), 'meters', (e ->> 'meters')::integer)), '[]'::jsonb)
      into v_places from (select e from jsonb_array_elements(p_meta -> 'pharmacies') e limit 3) s
     where nullif(btrim(e ->> 'name'), '') is not null and (e ->> 'meters') ~ '^[0-9]{1,6}$';
  end if;
  v_self := (v_who ->> 'self_managed')::boolean;
  v_meta := jsonb_build_object('item_id', p_item, 'item_name', left(btrim(v_item.name), 80),
    'person', v_who ->> 'person', 'days_left', greatest(coalesce((p_meta ->> 'days_left')::integer, 0), 0),
    'suggested_qty', v_qty, 'pharmacies', v_places);

  begin
    perform set_config('zad.chore_response', 'on', true);
    perform set_config('zad.medicine_task', 'on', true);
    insert into public.family_chores (family_id, assigned_to, title, reward_amount, assigned_by, response_status, responded_at,
                                      source_kind, source_ref, source_meta)
    values ((v_who ->> 'family_id')::uuid, (v_who ->> 'responsible_member')::uuid, left('جيب ' || btrim(v_item.name), 120), null,
            null, case when v_self then 'accepted' else 'pending' end, case when v_self then now() end,
            'medicine_refill', p_item, v_meta)
    returning * into v_chore;
    perform set_config('zad.chore_response', '', true);
    perform set_config('zad.medicine_task', '', true);
  exception when unique_violation then
    perform set_config('zad.chore_response', '', true);
    perform set_config('zad.medicine_task', '', true);
    return jsonb_build_object('ok', true, 'duplicate', true);
  end;

  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id, previous_state, new_state, status, result_summary)
  values ((v_who ->> 'responsible_user')::uuid, 'daily', 'family_chore_assign',
          jsonb_build_object('family_id', v_who -> 'family_id', 'assignee_member', v_who -> 'responsible_member',
                             'title', v_chore.title, 'medicine_item', p_item),
          'family_chores', v_chore.id, null, to_jsonb(v_chore), 'applied', 'medicine refill task proposed');

  insert into public.chat_messages (family_id, sender_id, message, message_type, metadata)
  values (v_chore.family_id, 'zad_ai', case when v_msg = '' then v_chore.title else v_msg end, 'CHORE_ASSIGN',
          jsonb_build_object('chore_id', v_chore.id)::text);

  return jsonb_build_object('ok', true, 'duplicate', false, 'chore_id', v_chore.id,
                            'responsible_user', v_who -> 'responsible_user', 'self_managed', v_self);
end;
$$;

-- ── الإنجاز وتسجيل التوريد ──────────────────────────────────────────────────────────────────
create or replace function public.zad_medicine_task_done(p_chore uuid, p_quantity integer default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_old public.family_chores%rowtype;
  v_new public.family_chores%rowtype;
  v_me public.family_members%rowtype;
  v_item public.zad_pharmacy_items%rowtype;
  v_qty integer;
  v_added uuid;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select * into v_old from public.family_chores where id = p_chore and source_kind = 'medicine_refill' for update;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  select * into v_me from public.family_members where user_id = v_uid and family_id = v_old.family_id;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if v_old.assigned_to is distinct from v_me.id then return jsonb_build_object('ok', false, 'reason', 'not_yours'); end if;
  if v_old.is_completed then return jsonb_build_object('ok', true, 'already', true); end if;
  if v_old.response_status = 'pending' then return jsonb_build_object('ok', false, 'reason', 'not_accepted'); end if;

  select * into v_item from public.zad_pharmacy_items where id = v_old.source_ref for update;
  if not found then return jsonb_build_object('ok', false, 'reason', 'medicine_gone'); end if;
  if v_item.user_id <> v_uid and not exists (
       select 1 from public.family_members o
        where o.user_id = v_item.user_id and o.family_id = v_old.family_id and v_me.role = 'admin') then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  v_qty := coalesce(p_quantity, (v_old.source_meta ->> 'suggested_qty')::integer, 30);
  if v_qty not between 1 and 10000 then return jsonb_build_object('ok', false, 'reason', 'invalid_quantity'); end if;

  -- التوريد: صف بـid المهمة (إعادة الإرسال من الـoutbox ماتضيفش تاني)، والكمية على رصيد الدوا.
  insert into public.zad_pharmacy_restocks (id, user_id, item_id, quantity)
  values (p_chore, v_item.user_id, v_item.id, v_qty) on conflict (id) do nothing returning id into v_added;
  if v_added is not null then
    update public.zad_pharmacy_items set remaining_quantity = remaining_quantity + v_qty where id = v_item.id;
  end if;

  perform set_config('zad.family_ledger', 'on', true);
  perform set_config('zad.chore_response', 'on', true);
  perform set_config('zad.medicine_task', 'on', true);
  update public.family_chores set is_completed = true, completed_at = now(), completed_by = v_uid
   where id = p_chore returning * into v_new;
  perform set_config('zad.medicine_task', '', true);
  perform set_config('zad.chore_response', '', true);
  perform set_config('zad.family_ledger', '', true);

  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id, previous_state, new_state, status, result_summary)
  values (v_uid, 'app_chat', 'medicine_task_done',
          jsonb_build_object('chore_id', p_chore, 'item_id', v_item.id, 'quantity', v_qty, 'restocked', v_added is not null),
          'family_chores', p_chore, to_jsonb(v_old), to_jsonb(v_new), 'applied', 'medicine refill recorded');

  return jsonb_build_object('ok', true, 'already', false, 'item_id', v_item.id, 'added', case when v_added is null then 0 else v_qty end);
end;
$$;

-- التراجع عن الإنجاز: الكمية بترجع وصف التوريد بيتمسح (بس لو كان اتسجّل بالمهمة دي).
create or replace function public.zad_medicine_task_take_back(p_chore uuid, p_input jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_row public.zad_pharmacy_restocks%rowtype;
begin
  delete from public.zad_pharmacy_restocks where id = p_chore returning * into v_row;
  if v_row.id is not null then
    update public.zad_pharmacy_items set remaining_quantity = greatest(0, remaining_quantity - v_row.quantity) where id = v_row.item_id;
  end if;
end;
$$;

do $rt$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'family_chores') then
    alter publication supabase_realtime add table public.family_chores;
  end if;
end
$rt$;

-- ── التراجع: نسخة 20261202010000 + medicine_task_done ────────────────────────────

create or replace function public.zad_agent_undo(p_action_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_uid uuid := auth.uid();
  v_act public.agent_actions%rowtype;
  v_owner_col text;
  v_set text;
  v_rows int;
  v_newer int;
  v_scope text;
  v_exists boolean;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;

  if p_action_id is null then
    select * into v_act from public.agent_actions
     where user_id = v_uid and status = 'applied' and target_table is not null and target_id is not null
     order by seq desc limit 1;
  else
    select * into v_act from public.agent_actions
     where id = p_action_id and user_id = v_uid;
  end if;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'no_action_to_undo');
  end if;
  if v_act.status = 'undone' then
    return jsonb_build_object('ok', false, 'error', 'already_undone');
  end if;
  if v_act.status = 'rejected' then
    return jsonb_build_object('ok', false, 'error', 'action_never_applied');
  end if;
  if v_act.target_table is null or v_act.target_id is null then
    return jsonb_build_object('ok', false, 'error', 'action_not_undoable');
  end if;

  v_owner_col := case v_act.target_table
    when 'zad_transactions'      then 'user_id'
    when 'zad_inventory'         then 'user_id'
    when 'zad_pharmacy_items'    then 'user_id'
    when 'zad_pharmacy_doses'    then 'user_id'
    when 'zad_shopping_list'     then 'user_id'
    when 'zad_obligations'       then 'user_id'
    when 'zad_subscriptions'     then 'user_id'
    when 'zad_debts'             then 'user_id'
    when 'zad_maintenance_items' then 'user_id'
    when 'zad_documents'         then 'user_id'
    when 'zad_appointments'      then 'user_id'
    when 'zad_memory'            then 'user_id'
    when 'zad_category_budgets'  then 'user_id'
    when 'zad_users'             then 'id'
    when 'family_chores'         then 'family_id'
    else null
  end;
  if v_owner_col is null then
    return jsonb_build_object('ok', false, 'error', 'table_not_undoable', 'table', v_act.target_table);
  end if;

  -- المخزن والقايمة للبيت (20261011160000): الصف بتاع اللي بيتراجع أو بتاع عيلته، زي RLS بتاعهم.
  -- مهام العيلة (E27c): عضو في عيلة الصف. المكتوب في agent_actions هو اللي اتسجل باسم المنادي، والعيلة بتتفحص هنا.
  v_scope := case
    when v_act.target_table = 'family_chores'
      then 't.family_id in (select m.family_id from public.family_members m where m.user_id = $2)'
    when v_act.target_table in ('zad_inventory', 'zad_shopping_list')
      then format('(t.%1$I = $2 or t.family_id in (select m.family_id from public.family_members m where m.user_id = $2))', v_owner_col)
    else format('t.%I = $2', v_owner_col)
  end;

  -- رد المستلم (قبول أو رفض) نهائي: مايتراجعش أبداً. التراجع للإسناد اللي لسه pending بس.
  if v_act.tool_name = 'family_chore_respond' then
    return jsonb_build_object('ok', false, 'error', 'chore_response_final');
  end if;

  -- إسناد مهمة (E27c): مايتراجعش بعد ما المستلم رد أو المهمة خلصت، عشان الإسناد مايتمسحش من تحت إيده.
  -- الإسناد لنفسك (accepted من أول لحظة) بيتراجع طول ما المهمة ماخلصتش.
  if v_act.target_table = 'family_chores' and v_act.tool_name = 'family_chore_assign' then
    declare
      v_chore public.family_chores%rowtype;
      v_self boolean := (v_act.new_state ->> 'assigned_to') is not distinct from (v_act.new_state ->> 'assigned_by');
    begin
      select * into v_chore from public.family_chores where id = v_act.target_id;
      if found then
        if v_chore.is_completed then
          return jsonb_build_object('ok', false, 'error', 'chore_completed');
        end if;
        if not v_self and (v_chore.response_status <> 'pending' or v_chore.responded_at is not null) then
          return jsonb_build_object('ok', false, 'error', 'chore_already_answered');
        end if;
      end if;
    end;
  end if;

  select count(*) into v_newer from public.agent_actions
   where user_id = v_uid
     and target_table = v_act.target_table
     and target_id = v_act.target_id
     and status = 'applied'
     and seq > v_act.seq;
  if v_newer > 0 then
    return jsonb_build_object('ok', false, 'error', 'newer_action_exists', 'newer_count', v_newer);
  end if;

  -- أعمدة الرد على المهمة بتتغير من الـRPCs وهنا بس (zad_family_chores_response_guard).
  if v_act.target_table = 'family_chores' then
    perform set_config('zad.chore_response', 'on', true);
    perform set_config('zad.family_ledger', 'on', true);
  end if;

  if v_act.previous_state is null then
    if v_act.target_table = 'zad_users' then
      return jsonb_build_object('ok', false, 'error', 'profile_delete_refused');
    end if;
    execute format('delete from public.%I t where t.id = $1 and ', v_act.target_table) || v_scope
      using v_act.target_id, v_uid;
    get diagnostics v_rows = row_count;

  else
    if v_act.new_state is null
       and (v_act.previous_state ->> v_owner_col)::uuid is distinct from v_uid
       and not (v_act.target_table in ('zad_inventory', 'zad_shopping_list')
                and (v_act.previous_state ->> 'family_id')::uuid in
                    (select m.family_id from public.family_members m where m.user_id = v_uid))
       and not (v_act.target_table = 'family_chores'
                and (v_act.previous_state ->> 'family_id')::uuid in
                    (select m.family_id from public.family_members m where m.user_id = v_uid)) then
      return jsonb_build_object('ok', false, 'error', 'ownership_mismatch');
    end if;

    execute format('select exists (select 1 from public.%I where id = $1)', v_act.target_table)
      into v_exists using v_act.target_id;

    if v_act.new_state is null and not v_exists then
      -- حذف حقيقي: الصف بيرجع بنفس الـid.
      begin
        execute format(
          'insert into public.%I select * from jsonb_populate_record(null::public.%I, $1)',
          v_act.target_table, v_act.target_table
        ) using v_act.previous_state;
        get diagnostics v_rows = row_count;
      exception when unique_violation then
        return jsonb_build_object('ok', false, 'error', 'row_exists', 'table', v_act.target_table);
      end;
      -- صف السلة بتاع الحذف ده اتقفل، عشان «رجّع اللي اتمسح» مايرجعوش تاني.
      update public.zad_trash set restored_at = now()
       where table_name = v_act.target_table and row_id = v_act.target_id and user_id = v_uid and restored_at is null;
    else
      -- تعديل، أو «حذف» ناعم والصف لسه موجود (delete_obligation = active false): الأعمدة اللي اتغيرت بترجع.
      select string_agg(format('%I = r.%I', k, k), ', ')
        into v_set
        from jsonb_object_keys(v_act.previous_state) k
       where k <> 'id' and k <> v_owner_col;

      if v_set is null then
        return jsonb_build_object('ok', false, 'error', 'nothing_to_restore');
      end if;

      execute format(
        'update public.%I t set %s from (select * from jsonb_populate_record(null::public.%I, $3)) r
          where t.id = $1 and ' || v_scope, v_act.target_table, v_set, v_act.target_table
      ) using v_act.target_id, v_uid, v_act.previous_state;
      get diagnostics v_rows = row_count;
    end if;
  end if;

  if v_act.target_table = 'family_chores' then
    perform set_config('zad.chore_response', '', true);
    perform set_config('zad.family_ledger', '', true);
  end if;

  -- E27c+: إنجاز مهمة دوا (medicine_task_done) بيتراجع بالدوا كمان: الكمية اللي اتضافت بترجع، وصف التوريد (id = id المهمة) بيتمسح.
  if v_act.tool_name = 'medicine_task_done' and v_rows > 0 then
    perform public.zad_medicine_task_take_back(v_act.target_id, v_act.input);
  end if;

  if v_rows = 0 then
    return jsonb_build_object('ok', false, 'error', 'target_row_missing', 'table', v_act.target_table);
  end if;

  update public.agent_actions
     set status = 'undone', undone_at = now()
   where id = v_act.id;

  -- The round that produced this action is now a reverted round (null trace = no-op). Never fails the undo.
  begin
    perform public.zad_round_mark(v_act.trace_id, 'reverted');
  exception when others then
    null;
  end;

  return jsonb_build_object(
    'ok', true,
    'action_id', v_act.id,
    'tool_name', v_act.tool_name,
    'table', v_act.target_table,
    'rows', v_rows
  );
end;
$function$;

-- ── الصلاحيات ───────────────────────────────────────────────────────────────
revoke all on function public.zad_family_chores_source_guard() from public, anon, authenticated;
revoke all on function public.zad_medicine_responsible(uuid) from public, anon, authenticated;
revoke all on function public.zad_medicine_task_take_back(uuid, jsonb) from public, anon, authenticated;
revoke all on function public.zad_medicine_task_candidates(integer) from public, anon, authenticated;
grant execute on function public.zad_medicine_task_candidates(integer) to service_role;
revoke all on function public.zad_medicine_task_open(uuid, jsonb, text) from public, anon, authenticated;
grant execute on function public.zad_medicine_task_open(uuid, jsonb, text) to service_role;
revoke all on function public.zad_medicine_task_done(uuid, integer) from public, anon;
grant execute on function public.zad_medicine_task_done(uuid, integer) to authenticated;
revoke all on function public.zad_agent_undo(uuid) from public, anon;
grant execute on function public.zad_agent_undo(uuid) to authenticated;
