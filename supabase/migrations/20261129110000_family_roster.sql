-- شاشة «العيلة» (قرار المالك ٢٠٢٦-١١-٢٩): بطاقة كل فرد (أفاتار، دور، آخر ظهور، جرعات فايتة، مهام مفتوحة) + قايمة أفراد في بيت العيلة.
-- إضافات بس: مفاتيح zad_view_family وzad_view_family_home القديمة زي ما هي، والجديد أضيف (member.avatar/role/last_seen_at، وmembers[]).
--
-- الخصوصية (نفس مصفوفة 20261128190000، في zad_member_card):
--   القاصر: نفسه بس، ومن غير جرعات (القاصر أعمى عن الصيدلية).
--   فرد child: بيظهر لنفسه ولولي أمره (admin في نفس العيلة) بس، مش لأي بالغ تاني حتى بموافقة.
--   بالغ ← بالغ في نفس العيلة: الاسم والدور والأفاتار دايماً. جرعات فايتة بموافقة 'medicines' بس، ومهام مفتوحة وآخر ظهور
--   بموافقة 'tasks' (أو medicines لآخر ظهور). من غير الموافقة الحقل null (مش صفر، عشان الشاشة ماتقولش «مفيش»).
--   ولي الأمر ← طفله: المهام والظهور دايماً، والجرعات بالموافقة التلقائية (zad_family_shares) زي RLS.
-- «التزام» = جرعات zad_pharmacy_doses.status = 'missed' آخر ٧ أيام (نفس تعريف zad_view_family) + مهام مفتوحة (agent_tasks.status = 'pending'
-- + family_chores.is_completed = false المسندة له).
-- مابتكتبش في أي جدول.

-- بطاقة فرد واحد بعين المنادي (auth.uid()). null = مايتشافش خالص. داخلية: مش بتتنادى من العميل.
create or replace function public.zad_member_card(p_subject uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_self boolean;
  fm public.family_members%rowtype;
  v_guard boolean; v_meds boolean; v_tasks boolean;
  v_avatar text;
  v_missed int; v_open int;
begin
  if v_me is null or p_subject is null then return null; end if;
  v_self := p_subject = v_me;
  -- القاصر مايشوفش حد غير نفسه.
  if not v_self and public.zad_is_minor_user(v_me) then return null; end if;
  select f.* into fm from public.family_members f
   where f.user_id = p_subject
     and (v_self or f.family_id in (select a.family_id from public.family_members a where a.user_id = v_me))
   order by f.created_at, f.id limit 1;
  if not found then return null; end if;
  v_guard := public.zad_i_guard(p_subject);
  -- الطفل لنفسه ولولي أمره بس.
  if not v_self and fm.role = 'child' and not v_guard then return null; end if;
  v_meds := public.zad_family_share_granted(v_me, p_subject, 'medicines') and not (v_self and public.zad_is_minor_user(v_me));
  v_tasks := v_guard or public.zad_family_share_granted(v_me, p_subject, 'tasks');
  select coalesce(u.avatar_uri, fm.avatar_emoji) into v_avatar from (select 1) x left join public.zad_users u on u.id = p_subject;
  if v_meds then
    select count(*) into v_missed from public.zad_pharmacy_doses d
     where d.user_id = p_subject and d.status = 'missed' and d.scheduled_at >= now() - interval '7 days';
  end if;
  if v_tasks then
    select (select count(*) from public.agent_tasks t where t.user_id = p_subject and t.status = 'pending')
         + (select count(*) from public.family_chores c where c.assigned_to = fm.id and not coalesce(c.is_completed, false))
      into v_open;
  end if;
  return jsonb_build_object(
    'role', fm.role,
    'avatar', v_avatar,
    'last_seen_at', case when v_meds or v_tasks then fm.last_seen_at end,
    'missed_doses', v_missed,
    'open_tasks', v_open);
end $$;
revoke all on function public.zad_member_card(uuid) from public, anon, authenticated;
grant execute on function public.zad_member_card(uuid) to service_role;

-- قايمة أفراد العيلة: كل فرد بحساب في عيلة المنادي، بعد فلتر الخصوصية. القاصر: نفسه بس.
-- id = family_members.id، وuser_id حساب الفرد (للموافقات). kind: 'child' لو role = 'child' وإلا 'adult'.
create or replace function public.zad_view_family_roster()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  r record;
  v_card jsonb;
  v_members jsonb := '[]'::jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  for r in
    select x.* from (
      select distinct on (f.user_id) f.id, f.user_id, f.role, f.created_at,
             coalesce(nullif(btrim(f.alias), ''), nullif(btrim(u.name), '')) as name
        from public.family_members f
        left join public.zad_users u on u.id = f.user_id
       where f.user_id is not null
         and f.family_id in (select a.family_id from public.family_members a where a.user_id = v_me)
       order by f.user_id, f.created_at, f.id
    ) x
    order by (x.user_id = v_me) desc, x.created_at, x.id
  loop
    v_card := public.zad_member_card(r.user_id);
    continue when v_card is null;
    v_members := v_members || jsonb_build_array(jsonb_build_object(
      'id', r.id, 'user_id', r.user_id, 'is_me', r.user_id = v_me, 'name', r.name,
      -- مفتاح zad_view_family(p_member_id): فرد البيت (zad_household_members) عند المشاهد المربوط بالحساب ده، أو «أنا». null لو مفيش.
      'household_member_id', (select h.id from public.zad_household_members h
                               where h.user_id = v_me and h.archived_at is null
                                 and ((h.kind = 'self' and r.user_id = v_me) or h.linked_user_id = r.user_id)
                               order by (h.kind = 'self') desc, h.created_at limit 1),
      'kind', case when r.role = 'child' then 'child' else 'adult' end,
      'role', v_card -> 'role', 'avatar', v_card -> 'avatar', 'last_seen_at', v_card -> 'last_seen_at',
      'missed_doses', v_card -> 'missed_doses', 'open_tasks', v_card -> 'open_tasks'));
  end loop;
  return jsonb_build_object('ok', true, 'view', 'family_roster', 'members', v_members, 'available_actions', '[]'::jsonb);
end $$;
revoke all on function public.zad_view_family_roster() from public, anon;
grant execute on function public.zad_view_family_roster() to authenticated;

-- ── zad_view_family: member.avatar / role / last_seen_at (إضافة) ─────────────────────────────────
create or replace function public.zad_view_family(p_member_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  m public.zad_household_members%rowtype;
  v_subject uuid;
  v_owner boolean;
  v_nums jsonb := '{}'::jsonb;
  v_sections text[] := '{}';
  v_n numeric; v_c int;
  v_actions jsonb := '[]'::jsonb;
  v_minor boolean := public.zad_i_am_minor();
  v_share_all boolean;
  v_card jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select * into m from public.zad_household_members where id = p_member_id and archived_at is null;
  if not found then return jsonb_build_object('ok', false, 'reason', 'member_not_found'); end if;
  v_owner := m.user_id = v_me;
  -- بطاقة الفرد (الأفاتار والدور وآخر ظهور) من الحساب المربوط؛ null لو مفيش حساب أو مش مسموح (zad_member_card).
  v_card := public.zad_member_card(case when m.kind = 'self' then m.user_id else m.linked_user_id end);

  -- P2.5: القاصر مايشوفش غير أهدافه هو. أي فرد تاني مرفوض.
  if v_minor then
    if not v_owner then return jsonb_build_object('ok', false, 'reason', 'minor_no_access'); end if;
    select count(*) into v_c from public.agent_goals where user_id = v_me and member_id = m.id and status = 'active';
    return jsonb_build_object(
      'ok', true, 'view', 'family',
      'member', jsonb_build_object('id', m.id, 'name', m.display_name, 'kind', m.kind) || jsonb_build_object('avatar', v_card -> 'avatar', 'role', v_card -> 'role', 'last_seen_at', v_card -> 'last_seen_at'),
      'relation', 'self', 'sections', to_jsonb(array['goals']),
      'numbers', jsonb_build_object('goals_active', public.zad_view_num(v_c, 'agent_goals.member_id')),
      'available_actions', '[]'::jsonb);
  end if;

  if not v_owner then
    if m.kind = 'child' then return jsonb_build_object('ok', false, 'reason', 'child_requires_guardian'); end if;
    v_subject := case when m.kind = 'self' then m.user_id else m.linked_user_id end;
    -- من غير حساب = مفيش حد يوافق غير صاحب البيت. نفس رد «مش موجود» عشان مانأكدش وجود فرد لغريب.
    if v_subject is null or v_subject = v_me then return jsonb_build_object('ok', false, 'reason', 'member_not_found'); end if;
    v_share_all := public.zad_family_share_granted(v_me, v_subject, 'medicines');
    if not (v_share_all
         or public.zad_family_share_granted(v_me, v_subject, 'spending')
         or public.zad_family_share_granted(v_me, v_subject, 'tasks')
         or public.zad_family_adults_together(v_subject)) then
      return jsonb_build_object('ok', false, 'reason', 'consent_required');
    end if;
    -- موافقة صريحة على 'medicines' = كل أدويته. من غيرها: الصيدلية المنزلية المفتوحة للبالغين، واللي مش is_private بس.
    if v_share_all or public.zad_family_adults_together(v_subject) then
      select count(*) into v_c from public.zad_pharmacy_items
       where user_id = v_subject and coalesce(remaining_quantity, 1) > 0 and (v_share_all or not is_private);
      v_nums := v_nums || jsonb_build_object('medicines_active', public.zad_view_num(v_c, 'zad_pharmacy_items.remaining_quantity'));
      v_sections := array_append(v_sections, 'medicines');
    end if;
    if public.zad_family_share_granted(v_me, v_subject, 'spending') then
      select coalesce(sum(amount), 0) into v_n from public.zad_transactions
       where user_id = v_subject and txn_kind = 'expense' and created_at >= now() - interval '30 days';
      v_nums := v_nums || jsonb_build_object('spent_30d', public.zad_view_num(round(v_n, 2), 'zad_transactions.amount'));
      v_sections := array_append(v_sections, 'spending');
    end if;
    if public.zad_family_share_granted(v_me, v_subject, 'tasks') then
      select count(*) into v_c from public.zad_appointments
       where user_id = v_subject and status = 'upcoming' and starts_at >= now() and starts_at < now() + interval '7 days';
      v_nums := v_nums || jsonb_build_object('appointments_7d', public.zad_view_num(v_c, 'zad_appointments.starts_at'));
      v_sections := array_append(v_sections, 'tasks');
    end if;
  else
    -- صاحب البيت (ولي الأمر): بيانات الفرد نفسه من الصفوف اللي عليها member_id.
    select count(*) into v_c from public.agent_goals where user_id = v_me and member_id = m.id and status = 'active';
    v_nums := v_nums || jsonb_build_object('goals_active', public.zad_view_num(v_c, 'agent_goals.member_id'));
    select count(*), count(*) filter (where low_stock_threshold is not null and quantity <= low_stock_threshold)
      into v_c, v_n from public.zad_inventory where user_id = v_me and member_id = m.id;
    v_nums := v_nums || jsonb_build_object('inventory_items', public.zad_view_num(v_c, 'zad_inventory.member_id'),
                                           'low_stock', public.zad_view_num(v_n, 'zad_inventory.quantity<=low_stock_threshold'));
    -- P1.3b: الأدوية والجرعات الفايتة. zad_pharmacy_items مافيهوش member_id: family_member_id بيشاور على family_members
    -- (عضو بحساب، مش فرد البيت)، فالربط الوحيد المتاح هو for_person (الاسم الحر): «أنا» = for_person null،
    -- وغيره = نفس display_name (بعد trim وlower). مفيش عمود جديد. 'فايتة' = صف zad_pharmacy_doses.status = 'missed'
    -- (حكم النظام اللي بتكتبه zad_enqueue_missed_doses، مش 'skipped' اللي هو إجابة العميل) في آخر ٧ أيام.
    select count(*) into v_c from public.zad_pharmacy_items p
     where p.user_id = v_me and coalesce(p.remaining_quantity, 1) > 0
       and (case when m.kind = 'self' then p.for_person is null
                 else lower(btrim(p.for_person)) = lower(btrim(m.display_name)) end);
    v_nums := v_nums || jsonb_build_object('medicines_active', public.zad_view_num(v_c, 'zad_pharmacy_items.for_person'));
    select count(*) into v_c from public.zad_pharmacy_doses d
      join public.zad_pharmacy_items p on p.id = d.item_id and p.user_id = v_me
     where d.user_id = v_me and d.status = 'missed' and d.scheduled_at >= now() - interval '7 days'
       and (case when m.kind = 'self' then p.for_person is null
                 else lower(btrim(p.for_person)) = lower(btrim(m.display_name)) end);
    v_nums := v_nums || jsonb_build_object('missed_doses_7d', public.zad_view_num(v_c, 'zad_pharmacy_doses.status'));
    v_sections := array['goals', 'inventory', 'medicines'];
    v_actions := jsonb_build_array(jsonb_build_object('id', 'add_goal', 'label', 'ضيف هدف'));
  end if;

  return jsonb_build_object(
    'ok', true, 'view', 'family',
    'member', jsonb_build_object('id', m.id, 'name', m.display_name, 'kind', m.kind) || jsonb_build_object('avatar', v_card -> 'avatar', 'role', v_card -> 'role', 'last_seen_at', v_card -> 'last_seen_at'),
    'relation', case when v_owner then 'guardian' else 'consented' end,
    'sections', to_jsonb(v_sections),
    'numbers', v_nums,
    'available_actions', v_actions
  );
end $$;

-- ── zad_view_family_home: members[] (إضافة) ──
create or replace function public.zad_view_family_home()
returns jsonb language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_inv int; v_meds int; v_chores int; v_adults int;
  v_budget jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select count(*) into v_chores from public.family_chores c
   where c.family_id in (select public.get_my_family_ids()) and not coalesce(c.is_completed, false);
  if public.zad_i_am_minor() then
    return jsonb_build_object('ok', true, 'view', 'family_home', 'relation', 'minor',
      'numbers', jsonb_build_object('chores_open', public.zad_view_num(v_chores, 'family_chores.is_completed')),
      'members', public.zad_view_family_roster() -> 'members',
      'available_actions', '[]'::jsonb);
  end if;
  select count(*) into v_inv from public.zad_inventory where family_id in (select public.get_my_family_ids());
  select count(*) into v_meds from public.zad_pharmacy_items where coalesce(remaining_quantity, 1) > 0;
  select count(distinct b.user_id) into v_adults
    from public.family_members a join public.family_members b on b.family_id = a.family_id and coalesce(b.role, 'member') <> 'child'
   where a.user_id = v_me;
  v_budget := public.zad_family_budget_total();
  return jsonb_build_object('ok', true, 'view', 'family_home', 'relation', 'adult',
    'numbers', jsonb_build_object(
      'inventory_items', public.zad_view_num(v_inv, 'zad_inventory.family_id'),
      'medicines_visible', public.zad_view_num(v_meds, 'zad_pharmacy_items.is_private'),
      'chores_open', public.zad_view_num(v_chores, 'family_chores.is_completed'),
      'adults', public.zad_view_num(v_adults, 'family_members.role'),
      'budget_total', v_budget),
    'members', public.zad_view_family_roster() -> 'members',
      'available_actions', '[]'::jsonb);
end $$;

revoke all on function public.zad_view_family_home() from public, anon;
grant execute on function public.zad_view_family_home() to authenticated;
revoke all on function public.zad_view_family(uuid) from public, anon;
grant execute on function public.zad_view_family(uuid) to authenticated;
