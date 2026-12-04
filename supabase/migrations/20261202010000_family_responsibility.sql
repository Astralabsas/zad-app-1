-- E27c (السيرفر): مسؤولية مرنة في العيلة. مين دعا مين، سمات الفرد، إسناد مهمة بقبول/رفض، واقتراح مين ياخدها.
--
-- القرارات (كلها في السيرفر، Dart بيعرض بس):
--   * «الشخص المسؤول» عن فرد = family_members.invited_by (auth user id اللي دعاه). مفيش جدول دعوات: الدعوة = invite_code
--     على family_groups. المصدر الصادق لـinvited_by = family_groups.invite_issued_by، وهو اللي أنشأ العيلة أو لف الكود
--     آخر مرة (تريجر على family_groups بياخد auth.uid()). تريجر BEFORE INSERT على family_members بيكتبه عند الانضمام
--     (من غير ما نعيد تعريف zad_create_family/zad_join_family). اللي انضموا قبل الميجريشن: invited_by = null (غير معروف)،
--     ومسؤوليتهم للأدمن بس.
--   * سمات الفرد (member_kind، birth_year) بيعدّلها الأدمن أو المسؤول عن الفرد من zad_family_set_member_traits بس.
--     التعديل المباشر من العميل على الأعمدة التلاتة مرفوض (تريجر).
--   * family_chores: assigned_by (family_members.id للي أسند)، response_status (pending/accepted/rejected، القديم accepted)،
--     response_reason، responded_at. الأعمدة دي بتتغير من الـRPCs وzad_agent_undo بس.
--   * مسؤول واحد لكل مهمة: assigned_to. الرفض بيرجّعها لـassigned_by (أو لأول أدمن لو مجهول) بحالة rejected وسبب اختياري.
--   * مفيش فلوس: zad_family_chore_assign مالهاش مكافأة أصلاً (reward_amount = null دايماً)، لا للقاصر ولا لغيره.
--     المكافأة لسه بتمشي من family.chore_added (الأدمن بس، زي ما هي).
--   * التراجع: كل إسناد/رد بيتكتب في agent_actions (target_table family_chores) وzad_agent_undo اتعلّم الجدول ده
--     (نسخة 20261129090000 + family_chores، والصلاحية = عضو في نفس عيلة الصف).
--   * الشات: مفيش قناة جديدة. zad_chat_messages_guard مابيرفضش نوع رسالة مجهول، فالتطبيق بيبعت صف chat_messages عادي
--     بـmessage_type = 'CHORE_ASSIGN' وmetadata = {"chore_id": "<uuid>"} (النص في message). مفيش تغيير على الجارد.
--   * الرفض المتوقع إجابة jsonb {ok:false, reason} مش exception (زي zad_join_family). zad_family_chore_suggest قراية بس.

-- ── الأعمدة ─────────────────────────────────────────────────────────────────

alter table public.family_groups add column if not exists invite_issued_by uuid;
update public.family_groups set invite_issued_by = created_by where invite_issued_by is null;

alter table public.family_members add column if not exists invited_by uuid;
alter table public.family_members add column if not exists member_kind text;
alter table public.family_members add column if not exists birth_year integer;
alter table public.family_members drop constraint if exists family_members_member_kind_check;
alter table public.family_members add constraint family_members_member_kind_check
  check (member_kind is null or member_kind in ('parent', 'spouse', 'child', 'elder', 'relative', 'other'));
alter table public.family_members drop constraint if exists family_members_birth_year_check;
alter table public.family_members add constraint family_members_birth_year_check
  check (birth_year is null or birth_year between 1900 and 2100);

alter table public.family_chores add column if not exists assigned_by uuid;
alter table public.family_chores add column if not exists response_status text not null default 'accepted';
alter table public.family_chores add column if not exists response_reason text;
alter table public.family_chores add column if not exists responded_at timestamptz;
alter table public.family_chores drop constraint if exists family_chores_response_status_check;
alter table public.family_chores add constraint family_chores_response_status_check
  check (response_status in ('pending', 'accepted', 'rejected'));
alter table public.family_chores drop constraint if exists family_chores_response_reason_len;
alter table public.family_chores add constraint family_chores_response_reason_len
  check (response_reason is null or char_length(response_reason) <= 300);

-- ── مين دعا مين ─────────────────────────────────────────────────────────────

create or replace function public.zad_family_groups_invite_issuer()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.invite_code is distinct from old.invite_code then
    new.invite_issued_by := coalesce(auth.uid(), new.created_by, new.invite_issued_by);
  end if;
  return new;
end;
$$;
drop trigger if exists family_groups_invite_issuer on public.family_groups;
create trigger family_groups_invite_issuer
  before insert or update of invite_code on public.family_groups
  for each row execute function public.zad_family_groups_invite_issuer();

create or replace function public.zad_family_members_record_inviter()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_issuer uuid;
begin
  if new.invited_by is null then
    select invite_issued_by into v_issuer from public.family_groups where id = new.family_id;
    -- اللي أنشأ العيلة مادعاهوش حد.
    if v_issuer is not null and v_issuer is distinct from new.user_id then
      new.invited_by := v_issuer;
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists family_members_record_inviter on public.family_members;
create trigger family_members_record_inviter
  before insert on public.family_members
  for each row execute function public.zad_family_members_record_inviter();

-- invited_by وmember_kind وbirth_year بتتغير من zad_family_set_member_traits بس (service role من غير JWT بيعدّي).
create or replace function public.zad_family_members_traits_guard()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or coalesce(current_setting('zad.family_traits', true), '') = 'on' then return new; end if;
  if new.invited_by is distinct from old.invited_by
     or new.member_kind is distinct from old.member_kind
     or new.birth_year is distinct from old.birth_year then
    raise exception 'traits_are_server_only' using errcode = '42501';
  end if;
  return new;
end;
$$;
drop trigger if exists family_members_traits_guard on public.family_members;
create trigger family_members_traits_guard
  before update on public.family_members
  for each row execute function public.zad_family_members_traits_guard();

-- الرد والإسناد على المهمة بيتغيروا من الـRPCs وzad_agent_undo بس.
create or replace function public.zad_family_chores_response_guard()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or coalesce(current_setting('zad.chore_response', true), '') = 'on' then return new; end if;
  if tg_op = 'INSERT' then
    if new.assigned_by is not null or new.response_status <> 'accepted'
       or new.response_reason is not null or new.responded_at is not null then
      raise exception 'response_is_server_only' using errcode = '42501';
    end if;
    return new;
  end if;
  if new.assigned_by is distinct from old.assigned_by
     or new.response_status is distinct from old.response_status
     or new.response_reason is distinct from old.response_reason
     or new.responded_at is distinct from old.responded_at then
    raise exception 'response_is_server_only' using errcode = '42501';
  end if;
  return new;
end;
$$;
drop trigger if exists family_chores_response_guard on public.family_chores;
create trigger family_chores_response_guard
  before insert or update on public.family_chores
  for each row execute function public.zad_family_chores_response_guard();

-- ── مساعد داخلي: المنادي أدمن، أو هو اللي دعا الفرد ده ────────────────────────

create or replace function public.zad_family_i_am_responsible(p_family uuid, p_member uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (
    exists (select 1 from public.family_members where family_id = p_family and user_id = auth.uid() and role = 'admin')
    or exists (select 1 from public.family_members where id = p_member and family_id = p_family and invited_by = auth.uid()));
$$;

-- ── سمات الفرد ──────────────────────────────────────────────────────────────
-- كل المدخلات اختيارية: null = سيب اللي موجود. المسح صريح: p_clear_kind / p_clear_birth_year = true (بتغلب على القيمة).
-- أدمن العيلة أو المسؤول عن الفرد.

create or replace function public.zad_family_set_member_traits(
  p_family uuid, p_member uuid, p_kind text default null, p_birth_year integer default null,
  p_clear_kind boolean default false, p_clear_birth_year boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if not exists (select 1 from public.family_members where family_id = p_family and user_id = v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if not exists (select 1 from public.family_members where id = p_member and family_id = p_family) then
    return jsonb_build_object('ok', false, 'reason', 'member_not_in_family');
  end if;
  if not public.zad_family_i_am_responsible(p_family, p_member) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  if p_kind is not null and p_kind not in ('parent', 'spouse', 'child', 'elder', 'relative', 'other') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_kind');
  end if;
  if p_birth_year is not null and p_birth_year not between 1900 and 2100 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_birth_year');
  end if;

  perform set_config('zad.family_traits', 'on', true);
  update public.family_members
     set member_kind = case when coalesce(p_clear_kind, false) then null else coalesce(p_kind, member_kind) end,
         birth_year = case when coalesce(p_clear_birth_year, false) then null else coalesce(p_birth_year, birth_year) end
   where id = p_member and family_id = p_family;
  perform set_config('zad.family_traits', '', true);

  return jsonb_build_object('ok', true, 'member_id', p_member);
end;
$$;

-- ── إسناد مهمة ──────────────────────────────────────────────────────────────
-- المنادي أدمن أو المسؤول عن المستلم. القاصر مايسندش. من غير فلوس. pending لحد ما المستلم يرد
-- (إسناد لنفسك = accepted على طول). بيتسجل في agent_actions فـzad_agent_undo بيمسحها.

create or replace function public.zad_family_chore_assign(
  p_family uuid, p_assignee_member uuid, p_title text, p_due text default null, p_minutes integer default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_me public.family_members%rowtype;
  v_title text := btrim(coalesce(p_title, ''));
  v_chore public.family_chores%rowtype;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select * into v_me from public.family_members where user_id = v_uid and family_id = p_family;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if v_me.role = 'child' or public.zad_is_minor_user(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_cannot_assign');
  end if;
  if not exists (select 1 from public.family_members where id = p_assignee_member and family_id = p_family) then
    return jsonb_build_object('ok', false, 'reason', 'assignee_not_in_family');
  end if;
  if not public.zad_family_i_am_responsible(p_family, p_assignee_member) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  if v_title = '' or char_length(v_title) > 120 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_title');
  end if;
  if p_minutes is not null and p_minutes not between 1 and 600 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_minutes');
  end if;
  if p_due is not null and char_length(p_due) > 40 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_due');
  end if;

  perform set_config('zad.chore_response', 'on', true);
  insert into public.family_chores
    (family_id, assigned_to, title, due_date, minutes, reward_amount, assigned_by, response_status, responded_at)
  values
    (p_family, p_assignee_member, v_title, nullif(btrim(p_due), ''), p_minutes, null, v_me.id,
     case when p_assignee_member = v_me.id then 'accepted' else 'pending' end,
     case when p_assignee_member = v_me.id then now() end)
  returning * into v_chore;
  perform set_config('zad.chore_response', '', true);

  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id, previous_state, new_state, status, result_summary)
  values (v_uid, 'app_chat', 'family_chore_assign',
          jsonb_build_object('family_id', p_family, 'assignee_member', p_assignee_member, 'title', v_title),
          'family_chores', v_chore.id, null, to_jsonb(v_chore), 'applied', 'chore assigned');

  return jsonb_build_object('ok', true, 'chore_id', v_chore.id, 'response_status', v_chore.response_status);
end;
$$;

-- ── رد المستلم ──────────────────────────────────────────────────────────────

create or replace function public.zad_family_chore_respond(p_chore uuid, p_accept boolean, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_old public.family_chores%rowtype;
  v_new public.family_chores%rowtype;
  v_me public.family_members%rowtype;
  v_back uuid;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select * into v_old from public.family_chores where id = p_chore for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  select * into v_me from public.family_members where user_id = v_uid and family_id = v_old.family_id;
  if not found then
    -- مهمة عيلة تانية = مفيش مهمة.
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if v_old.assigned_to is distinct from v_me.id then
    return jsonb_build_object('ok', false, 'reason', 'not_yours');
  end if;
  if v_old.is_completed then
    return jsonb_build_object('ok', false, 'reason', 'chore_done');
  end if;
  if v_old.response_status <> 'pending' then
    return jsonb_build_object('ok', false, 'reason', 'not_pending');
  end if;
  if v_reason is not null and char_length(v_reason) > 300 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_reason');
  end if;

  -- بترجع لمين أسندها، ولو مجهول (صف قديم) لأول أدمن في العيلة.
  v_back := v_old.assigned_by;
  if v_back is null or not exists (select 1 from public.family_members where id = v_back and family_id = v_old.family_id) then
    select id into v_back from public.family_members
     where family_id = v_old.family_id and role = 'admin' order by created_at, id limit 1;
  end if;

  -- تريجر zad_family_chores_guard (20260921150000) بيمنع غير الأدمن يحرّك مهمة عليها مكافأة؛ الرد ده قرار المستلم نفسه.
  perform set_config('zad.family_ledger', 'on', true);
  perform set_config('zad.chore_response', 'on', true);
  if p_accept then
    update public.family_chores
       set response_status = 'accepted', response_reason = null, responded_at = now()
     where id = p_chore returning * into v_new;
  else
    update public.family_chores
       set response_status = 'rejected', response_reason = v_reason, responded_at = now(),
           assigned_to = coalesce(v_back, assigned_to)
     where id = p_chore returning * into v_new;
  end if;
  perform set_config('zad.chore_response', '', true);
  perform set_config('zad.family_ledger', '', true);

  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id, previous_state, new_state, status, result_summary)
  values (v_uid, 'app_chat', 'family_chore_respond',
          jsonb_build_object('chore_id', p_chore, 'accept', p_accept, 'reason', v_reason),
          'family_chores', p_chore, to_jsonb(v_old), to_jsonb(v_new), 'applied',
          case when p_accept then 'chore accepted' else 'chore rejected' end);

  return jsonb_build_object('ok', true, 'chore_id', p_chore, 'response_status', v_new.response_status,
                            'assigned_to', v_new.assigned_to);
end;
$$;

-- عدّ بالمصري (للنص اللي بيرجع من zad_family_chore_suggest بس): ١ مهمة، ٢ مهمتين، ٣–١٠ مهام، بعد كده مهمة. نفس الفكرة للدقايق.
create or replace function public.zad_ar_chores(n integer) returns text language sql immutable as $$
  select case when n = 1 then 'مهمة' when n = 2 then 'مهمتين'
              when n between 3 and 10 then n || ' مهام' else n || ' مهمة' end;
$$;
create or replace function public.zad_ar_minutes(n integer) returns text language sql immutable as $$
  select case when n = 1 then 'دقيقة' when n = 2 then 'دقيقتين'
              when n between 3 and 10 then n || ' دقايق' else n || ' دقيقة' end;
$$;
revoke all on function public.zad_ar_chores(integer) from public, anon, authenticated;
revoke all on function public.zad_ar_minutes(integer) from public, anon, authenticated;

-- ── اقتراح مين ياخد المهمة (قراية بس، الأب/المنظّم هو اللي بيقرر) ───────────────
-- الترتيب: الأخف حِمل الأول. الحِمل = (دقايق مفتوحة + دقايق المهمة) ÷ دقايق الأسبوع المتاحة (family_chore_preferences،
-- الافتراضي ١٢٠). «مابيحبهاش» بتزود ١، و«بيحبها» بتنقص ٠٫٢٥. القاصر ظاهر بـcan_get_reward = false.

create or replace function public.zad_family_chore_suggest(p_family uuid, p_title text, p_minutes integer default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_title text := lower(btrim(coalesce(p_title, '')));
  v_mins integer := coalesce(p_minutes, 15);
  v_out jsonb;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if not exists (select 1 from public.family_members where family_id = p_family and user_id = v_uid) then
    raise exception 'not_in_family' using errcode = '42501';
  end if;
  if v_mins not between 1 and 600 then v_mins := 15; end if;

  with load as (
    select m.id, m.alias, m.role, m.user_id,
           count(c.id)::int as open_count,
           coalesce(sum(coalesce(c.minutes, 15)) filter (where c.id is not null), 0)::int as open_minutes,
           coalesce(p.minutes_per_week, 120) as capacity,
           exists (select 1 from unnest(coalesce(p.likes, '{}')) l where lower(btrim(l)) = v_title) as liked,
           exists (select 1 from unnest(coalesce(p.dislikes, '{}')) d where lower(btrim(d)) = v_title) as disliked
      from public.family_members m
      left join public.family_chore_preferences p on p.member_id = m.id
      left join public.family_chores c on c.assigned_to = m.id and c.family_id = m.family_id
           and not c.is_completed and c.response_status in ('pending', 'accepted')
     where m.family_id = p_family
     group by m.id, m.alias, m.role, m.user_id, p.minutes_per_week, p.likes, p.dislikes
  ), scored as (
    select l.*,
           round(((l.open_minutes + v_mins)::numeric / greatest(l.capacity, 1))
                 + case when l.disliked then 1 else 0 end - case when l.liked then 0.25 else 0 end, 3) as score
      from load l
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'member_id', s.id, 'alias', s.alias, 'open_count', s.open_count, 'open_minutes', s.open_minutes,
           'capacity_minutes', s.capacity, 'score', s.score, 'liked', s.liked, 'disliked', s.disliked,
           'can_get_reward', not (s.role = 'child' or public.zad_is_minor_user(s.user_id)),
           'reason',
             case when s.disliked then 'مابيحبش المهمة دي'
                  when s.liked then 'بيحب المهمة دي' else '' end
             || case when s.disliked or s.liked then '، ' else '' end
             || case when s.open_count = 0 then 'مفيش عليه حاجة دلوقتي'
                     else 'عليه ' || public.zad_ar_chores(s.open_count) || ' مفتوحة ('
                          || public.zad_ar_minutes(s.open_minutes) || ' من ' || s.capacity || ' في الأسبوع)' end
         ) order by s.score, s.open_minutes, s.id), '[]'::jsonb)
    into v_out from scored s;
  return v_out;
end;
$$;

-- ── التراجع: نسخة 20261129090000 + family_chores ─────────────────────────────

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
revoke all on function public.zad_family_groups_invite_issuer() from public, anon, authenticated;
revoke all on function public.zad_family_members_record_inviter() from public, anon, authenticated;
revoke all on function public.zad_family_members_traits_guard() from public, anon, authenticated;
revoke all on function public.zad_family_chores_response_guard() from public, anon, authenticated;
revoke all on function public.zad_family_i_am_responsible(uuid, uuid) from public, anon, authenticated;

revoke all on function public.zad_family_set_member_traits(uuid, uuid, text, integer, boolean, boolean) from public, anon;
grant execute on function public.zad_family_set_member_traits(uuid, uuid, text, integer, boolean, boolean) to authenticated;
revoke all on function public.zad_family_chore_assign(uuid, uuid, text, text, integer) from public, anon;
grant execute on function public.zad_family_chore_assign(uuid, uuid, text, text, integer) to authenticated;
revoke all on function public.zad_family_chore_respond(uuid, boolean, text) from public, anon;
grant execute on function public.zad_family_chore_respond(uuid, boolean, text) to authenticated;
revoke all on function public.zad_family_chore_suggest(uuid, text, integer) from public, anon;
grant execute on function public.zad_family_chore_suggest(uuid, text, integer) to authenticated;
revoke all on function public.zad_agent_undo(uuid) from public, anon;
grant execute on function public.zad_agent_undo(uuid) to authenticated;
