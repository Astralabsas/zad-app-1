-- E28 بند ١١: تصنيف تجربة الشراء من العميل («ضروري / شهوة أو صدفة / ما عجبنيش») لكل صنف اتشترى. سيرفر بس (مفيش واجهة لسه).
--
--   * جدول zad_purchase_ratings: تصنيف واحد لكل (صاحب الحساب، فرد البيت، الصنف). الصنف بالاسم (item_key = lower(btrim(اسم))).
--     RLS: القراية لصاحب الصف بس، والكتابة من الباب بس (مفيش insert/update/delete للعميل).
--   * الكتابة من الباب الوحيد: مجال جديد `purchase` (zad_intent_purchase) بنوع واحد purchase.rated
--     payload {item_name, rating: necessary|impulse|disliked, member_id?}. نفس الصنف تاني = تحديث التصنيف.
--     الرفض: name_invalid، rating_unknown، member_not_found.
--   * التراجع: كل تغيير بيتسجّل في agent_actions (tool purchase_rated، الجدول والصف، previous_state null لو جديد) فـzad_agent_undo
--     (نسخة 20261202090000 + zad_purchase_ratings) بيمسح الصف الجديد أو بيرجّع التصنيف القديم. نفس التصنيف تاني = unchanged من غير فعل.
--   * zad_commit_intent = نسخة 20261129050000 + 'purchase' في البادئات والتوزيع.
--   * القرار بعد كده في pantryPriorities.ts (disliked برا الاقتراحات، necessary أعلى، impulse أقل).

create table if not exists public.zad_purchase_ratings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  member_id uuid not null,
  item_key text not null check (char_length(item_key) between 2 and 120),
  item_name text not null check (char_length(item_name) between 2 and 120),
  rating text not null check (rating in ('necessary', 'impulse', 'disliked')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint zad_purchase_ratings_member_fk foreign key (member_id, user_id) references public.zad_household_members (id, user_id) on delete cascade,
  constraint zad_purchase_ratings_one_per_item unique (user_id, member_id, item_key)
);
alter table public.zad_purchase_ratings enable row level security;
drop policy if exists purchase_ratings_select_own on public.zad_purchase_ratings;
create policy purchase_ratings_select_own on public.zad_purchase_ratings for select using (auth.uid() = user_id);
revoke all on table public.zad_purchase_ratings from public, anon, authenticated;
grant select on table public.zad_purchase_ratings to authenticated;

create or replace function public.zad_intent_purchase(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_name text;
  v_rating text;
  v_member uuid;
  v_old public.zad_purchase_ratings%rowtype;
  v_new public.zad_purchase_ratings%rowtype;
  v_action uuid;
  v_existed boolean;
begin
  if p_kind <> 'purchase.rated' then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  v_name := btrim(coalesce(p_payload ->> 'item_name', ''));
  v_rating := p_payload ->> 'rating';
  if char_length(v_name) < 2 or char_length(v_name) > 120 then
    return jsonb_build_object('ok', false, 'reason', 'name_invalid');
  end if;
  if v_rating is null or v_rating not in ('necessary', 'impulse', 'disliked') then
    return jsonb_build_object('ok', false, 'reason', 'rating_unknown');
  end if;

  if nullif(btrim(coalesce(p_payload ->> 'member_id', '')), '') is not null then
    v_member := public.zad_intent_member(p_uid, p_payload ->> 'member_id');
    if v_member is null then
      return jsonb_build_object('ok', false, 'reason', 'member_not_found');
    end if;
  else
    v_member := public.zad_self_member(p_uid);
  end if;

  select * into v_old from public.zad_purchase_ratings
   where user_id = p_uid and member_id = v_member and item_key = lower(v_name) for update;

  v_existed := found;

  if v_existed and v_old.rating = v_rating then
    return jsonb_build_object('ok', true, 'row_id', v_old.id, 'payload', jsonb_build_object(
      'row_id', v_old.id, 'item_name', v_old.item_name, 'rating', v_rating, 'unchanged', true,
      'before', to_jsonb(v_old), 'after', to_jsonb(v_old)));
  end if;

  if v_existed then
    update public.zad_purchase_ratings set rating = v_rating, updated_at = now() where id = v_old.id returning * into v_new;
  else
    insert into public.zad_purchase_ratings (user_id, member_id, item_key, item_name, rating)
    values (p_uid, v_member, lower(v_name), v_name, v_rating) returning * into v_new;
  end if;

  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id, previous_state, new_state, status, result_summary)
  values (p_uid, 'app_chat', 'purchase_rated', jsonb_build_object('item_name', v_name, 'rating', v_rating),
          'zad_purchase_ratings', v_new.id, case when v_existed then to_jsonb(v_old) else null end, to_jsonb(v_new),
          'applied', 'صنّفت «' || v_name || '»')
  returning id into v_action;

  return jsonb_build_object('ok', true, 'row_id', v_new.id, 'payload', jsonb_build_object(
    'row_id', v_new.id, 'item_name', v_new.item_name, 'rating', v_rating, 'action_id', v_action,
    'before', case when v_existed then to_jsonb(v_old) else null end, 'after', to_jsonb(v_new)));
end;
$fn$;
revoke all on function public.zad_intent_purchase(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- ── الباب: نسخة 20261129050000 + purchase ───────────────────────────────────────────────────────────────
create or replace function public.zad_commit_intent(p_intent jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_claims jsonb := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb;
  v_uid uuid := auth.uid();
  v_kind text := p_intent ->> 'kind';
  v_cid text := p_intent ->> 'client_event_id';
  v_source text := coalesce(p_intent ->> 'source', 'model');
  v_payload jsonb := coalesce(p_intent -> 'payload', '{}'::jsonb);
  v_conf numeric;
  v_occurred timestamptz;
  v_member uuid;
  v_existing public.zad_events%rowtype;
  v_reason text;
  v_res jsonb;
  v_event_id uuid;
  v_trace text := nullif(btrim(coalesce(p_intent ->> 'trace_id', '')), '');
begin
  -- trace_id اختياري: لو شكله غلط بنتجاهله (التتبّع مايوقّفش كتابة).
  if v_trace is not null and length(v_trace) not between 8 and 64 then
    v_trace := null;
  end if;

  -- مين: JWT العميل لو موجود، وإلا (السيرفر) user_id اللي في النية. JWT عميل من غير sub = مرفوض.
  if v_uid is null then
    if v_claims ->> 'role' in ('authenticated', 'anon') then
      return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
    end if;
    begin
      v_uid := (p_intent ->> 'user_id')::uuid;
    exception when others then
      v_uid := null;
    end;
  end if;
  if v_uid is null or not exists (select 1 from auth.users where id = v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;

  -- الشكل: النوع (بادئة مجال معروف — النوع نفسه بتراجعه دالة المجال)، مفتاح التكرار، المصدر، الثقة، الوقت، الفرد.
  if v_kind is null or split_part(v_kind, '.', 1) not in ('inventory', 'shopping', 'pharmacy', 'money', 'subscription', 'debt',
                                                           'obligation', 'maintenance', 'document', 'appointment', 'settings', 'goal', 'trait', 'profile', 'family', 'purchase') then
    v_reason := 'unknown_kind';
  elsif v_cid is null or length(v_cid) not between 1 and 100 then
    v_reason := 'bad_client_event_id';
  elsif v_source not in ('manual', 'receipt', 'bank', 'model', 'cron') then
    v_reason := 'bad_source';
  elsif jsonb_typeof(v_payload) <> 'object' then
    v_reason := 'bad_payload';
  end if;
  if v_reason is null then
    begin
      v_conf := (p_intent ->> 'confidence')::numeric;
      v_occurred := coalesce((p_intent ->> 'occurred_at')::timestamptz, now());
    exception when others then
      v_reason := 'bad_shape';
    end;
  end if;
  if v_reason is null and v_conf is not null and v_conf not between 0 and 1 then
    v_reason := 'bad_confidence';
  end if;
  if v_reason is null then
    if p_intent ? 'member_id' then
      begin
        v_member := (p_intent ->> 'member_id')::uuid;
      exception when others then
        v_member := null;
      end;
      if v_member is null or not exists (
        select 1 from public.zad_household_members where id = v_member and user_id = v_uid and archived_at is null
      ) then
        v_reason := 'member_not_in_household';
      end if;
    else
      v_member := public.zad_self_member(v_uid);
    end if;
  end if;
  if v_reason is not null then
    insert into public.zad_guard_events (user_id, kind, reason, source, intent)
    values (v_uid, coalesce(v_kind, '?'), v_reason, v_source, p_intent);
    return jsonb_build_object('ok', false, 'reason', v_reason);
  end if;

  -- تكرار: نفس النتيجة.
  select * into v_existing from public.zad_events where user_id = v_uid and client_event_id = v_cid;
  if found then
    return jsonb_build_object('ok', true, 'duplicate', true, 'event_id', v_existing.id, 'kind', v_existing.kind,
      'row_id', v_existing.payload ->> 'row_id');
  end if;

  -- القيود والكتابة في دالة المجال، والحدث معاها. لو نفس المفتاح اتكتب في نفس اللحظة من طلب تاني: الكتابة بتترجع
  -- ونرجّع نتيجته.
  begin
    -- if/elsif مش case: case بيحضّر كل النداءات مرة واحدة ويقع لو دالة مجال لسه مش موجودة.
    if split_part(v_kind, '.', 1) = 'inventory' then
      v_res := public.zad_intent_inventory(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'shopping' then
      v_res := public.zad_intent_shopping(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'pharmacy' then
      v_res := public.zad_intent_pharmacy(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'money' then
      v_res := public.zad_intent_money(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'subscription' then
      v_res := public.zad_intent_subscription(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'debt' then
      v_res := public.zad_intent_debt(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'obligation' then
      v_res := public.zad_intent_obligation(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'maintenance' then
      v_res := public.zad_intent_maintenance(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'document' then
      v_res := public.zad_intent_document(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'appointment' then
      v_res := public.zad_intent_appointment(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'settings' then
      v_res := public.zad_intent_settings(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'goal' then
      v_res := public.zad_intent_goal(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'trait' then
      v_res := public.zad_intent_trait(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'profile' then
      v_res := public.zad_intent_profile(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'family' then
      v_res := public.zad_intent_family(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'purchase' then
      v_res := public.zad_intent_purchase(v_uid, v_kind, v_payload, v_occurred);
    end if;
    if (v_res ->> 'ok')::boolean is not true then
      v_reason := coalesce(v_res ->> 'reason', 'refused');
    else
      v_payload := v_res -> 'payload';
      insert into public.zad_events (user_id, member_id, client_event_id, kind, payload, occurred_at, source, confidence, trace_id)
      values (v_uid, v_member, v_cid, v_kind, v_payload, v_occurred, v_source, v_conf, v_trace)
      returning id into v_event_id;
    end if;
  exception when unique_violation then
    select * into v_existing from public.zad_events where user_id = v_uid and client_event_id = v_cid;
    if not found then
      raise;
    end if;
    return jsonb_build_object('ok', true, 'duplicate', true, 'event_id', v_existing.id, 'kind', v_existing.kind,
      'row_id', v_existing.payload ->> 'row_id');
  end;

  if v_reason is not null then
    insert into public.zad_guard_events (user_id, kind, reason, source, intent)
    values (v_uid, v_kind, v_reason, v_source, p_intent);
    return jsonb_build_object('ok', false, 'reason', v_reason, 'detail', v_res -> 'detail');
  end if;

  return jsonb_build_object('ok', true, 'duplicate', false, 'event_id', v_event_id, 'kind', v_kind,
    'row_id', v_res -> 'row_id', 'before', v_payload -> 'before', 'after', v_payload -> 'after', 'payload', v_payload);
end;
$fn$;

revoke all on function public.zad_commit_intent(jsonb) from public, anon, authenticated;
grant execute on function public.zad_commit_intent(jsonb) to service_role;

-- ── التراجع: نسخة 20261202090000 + zad_purchase_ratings ─────────────────────────────────────────────────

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
    when 'zad_purchase_ratings'  then 'user_id'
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
revoke all on function public.zad_agent_undo(uuid) from public, anon;
grant execute on function public.zad_agent_undo(uuid) to authenticated;
revoke all on function public.zad_commit_intent(jsonb) from public, anon, authenticated;
grant execute on function public.zad_commit_intent(jsonb) to service_role;
