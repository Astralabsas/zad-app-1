-- بند ٥ (قرار المالك، ZAD_FAMILY_PLAN «E29 إجابات»): المسؤول مارَدّش في حاجة عاجلة ⇒ إخطار الطرف المربوط التاني بس،
-- والمسؤولية ماتتنقلش. امتداد لـzad_urgent_relay (20261203190000) على zad_family_links، بالموافقات الموجودة بس:
--   * نفس شروط النسخة: مستلم التصعيد موافق (zad_urgent_relay_consent) ونايم، ومفيش في بيته حد صاحي مسموح له.
--     عيلته هي الأول زي ما هي؛ البيت التاني بعدها بس. ولحظة المستلم الأصلي مابتتلمسش.
--   * الربط لوحده مابيفتحش أي حاجة. لازم كمان:
--       جرعة دوا  : صاحب الدوا فاتح أدويته للشخص ده بالاسم (zad_home_link_med_shares)، والأدوية مش خاصة.
--       ميعاد قاصر / SOS قاصر : الطفل عليه جدول إقامة معتمد بين البيتين (zad_custody_schedules active)،
--                               والمستلم أدمن بالغ في البيت التاني.
--     ميعاد بالغ وSOS بالغ مابيعدّوش للبيت التاني أبداً.
--   * النسخة فيها إشعار العاجل بس: من غير عنوان الميعاد، ولا أسامي أفراد البيت التاني، ولا إن حد نايم، واسم الطفل
--     زي ما بيت المستلم مسمّيه. اسم الدوا بيتساب بس لأن المشاركة بتفتحه.

-- اسم الطفل زي ما بيت المستلم مسمّيه، أو null لو مفيش جدول معتمد يديله حق يتبلّغ.
create or replace function public.zad_urgent_linked_child(p_viewer uuid, p_child uuid)
returns table (link_id uuid, child_name text)
language sql stable security definer set search_path = public, pg_temp as $$
  select c.link_id,
         coalesce(
           case when c.family_a = mine.family_id
                then coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.id = c.b_member_id), c.b_name)
                else coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.id = c.a_member_id), c.a_name)
           end, 'الطفل')
    from public.family_members mine
    join public.zad_custody_children c
      on (c.family_a = mine.family_id and c.a_member_id = mine.id) or (c.family_b = mine.family_id and c.b_member_id = mine.id)
    join public.zad_custody_schedules s on s.child_id = c.id and s.status = 'active'
    cross join lateral (select case when c.family_a = mine.family_id then c.family_b else c.family_a end as family_id) other
   where mine.user_id = p_child
     and not public.zad_urgent_is_adult(p_child)
     and public.zad_home_link_joins(c.link_id, mine.family_id, other.family_id)
     and public.zad_home_link_manager(p_viewer, other.family_id)
     and public.zad_urgent_is_adult(p_viewer)
     and not public.zad_home_member(p_viewer, mine.family_id)
   limit 1;
$$;
revoke all on function public.zad_urgent_linked_child(uuid, uuid) from public, anon, authenticated;

-- الرابط اللي يسمح للمستلم يتبلّغ باللحظة دي، أو null. بيتفحص وقت الاختيار ووقت الإرسال.
create or replace function public.zad_urgent_linked_may(p_viewer uuid, p_moment text, p_facts jsonb)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select case p_moment
    when 'urgent_dose_unconfirmed' then (
      select x.link_id from public.zad_home_link_med_shares x
       where x.owner_id = (p_facts ->> 'patient_user_id')::uuid and x.viewer_id = p_viewer
         and public.zad_home_member(x.owner_id, x.owner_family)
         and public.zad_home_member(p_viewer, x.viewer_family)
         and not public.zad_home_member(p_viewer, x.owner_family)
         and public.zad_home_link_adult(x.owner_id) and public.zad_home_link_adult(p_viewer)
         and public.zad_home_link_joins(x.link_id, x.owner_family, x.viewer_family)
         and jsonb_array_length(coalesce(p_facts -> 'item_ids', '[]'::jsonb)) > 0
         and not exists (
           select 1 from jsonb_array_elements_text(p_facts -> 'item_ids') as i(item_id)
            where not exists (select 1 from public.zad_pharmacy_items p
                               where p.id = i.item_id::uuid and p.user_id = x.owner_id and not coalesce(p.is_private, false)))
       limit 1)
    when 'urgent_child_appointment_unconfirmed' then
      (select c.link_id from public.zad_urgent_linked_child(p_viewer, (p_facts ->> 'child_user_id')::uuid) c)
    when 'urgent_sos_unacked' then
      (select c.link_id from public.zad_urgent_linked_child(p_viewer, (p_facts ->> 'sender_user_id')::uuid) c)
  end;
$$;
revoke all on function public.zad_urgent_linked_may(uuid, text, jsonb) from public, anon, authenticated;

-- اللي بيتكتب في لحظة البيت التاني: معرّفات الفحص وأقل نص.
create or replace function public.zad_urgent_linked_facts(p_viewer uuid, p_moment text, p_facts jsonb)
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_strip_nulls(case p_moment
    when 'urgent_dose_unconfirmed' then jsonb_build_object(
      'patient_user_id', p_facts -> 'patient_user_id', 'subject_name', p_facts -> 'subject_name',
      'medicine_name', p_facts -> 'medicine_name', 'item_ids', p_facts -> 'item_ids',
      'scheduled_at', p_facts -> 'scheduled_at', 'time_zone', p_facts -> 'time_zone')
    when 'urgent_child_appointment_unconfirmed' then jsonb_build_object(
      'child_user_id', p_facts -> 'child_user_id', 'appointment_id', p_facts -> 'appointment_id',
      'starts_at', p_facts -> 'starts_at', 'time_zone', p_facts -> 'time_zone',
      'child_name', (select c.child_name from public.zad_urgent_linked_child(p_viewer, (p_facts ->> 'child_user_id')::uuid) c))
    when 'urgent_sos_unacked' then jsonb_build_object(
      'message_id', p_facts -> 'message_id', 'family_id', p_facts -> 'family_id',
      'sender_user_id', p_facts -> 'sender_user_id', 'scheduled_at', p_facts -> 'scheduled_at',
      'time_zone', p_facts -> 'time_zone',
      'sender_name', (select c.child_name from public.zad_urgent_linked_child(p_viewer, (p_facts ->> 'sender_user_id')::uuid) c))
  end);
$$;
revoke all on function public.zad_urgent_linked_facts(uuid, text, jsonb) from public, anon, authenticated;

-- من 20261203190000، ومعاها: مفيش صاحي في عيلته ⇒ صاحي من البيت المربوط.
create or replace function public.zad_urgent_relay(p_moment uuid)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v public.zad_voice_moments%rowtype;
  v_key text;
  v_to uuid;
  v_link uuid;
  v_facts jsonb;
begin
  select * into v from public.zad_voice_moments
   where id = p_moment
     and moment in ('urgent_dose_unconfirmed', 'urgent_appointment_unconfirmed',
                    'urgent_child_appointment_unconfirmed', 'urgent_sos_unacked');
  if v.id is null or v.facts ? 'relayed_from' then return null; end if;
  if not public.zad_urgent_relay_consented(v.user_id) or not public.zad_user_asleep(v.user_id) then return null; end if;
  v_key := 'relay:' || coalesce(v.dedupe_key, v.id::text);
  if exists (select 1 from public.zad_voice_moments x where x.moment = v.moment and x.dedupe_key = v_key) then return null; end if;

  select b.user_id into v_to
    from public.family_members a
    join public.family_members b on b.family_id = a.family_id and b.user_id <> a.user_id
   where a.user_id = v.user_id
     and (not v.facts ? 'family_id' or a.family_id = (v.facts ->> 'family_id')::uuid)
     and public.zad_urgent_relay_may(b.user_id, v.moment, v.facts)
     and not public.zad_user_asleep(b.user_id)
   order by public.zad_user_active_recently(b.user_id) desc,
            (coalesce(b.member_kind, '') in ('spouse', 'parent')) desc,
            (coalesce(b.role, '') = 'admin') desc, b.created_at, b.id
   limit 1;

  if v_to is not null then
    v_facts := v.facts || jsonb_build_object('relayed_from', v.user_id, 'relayed_from_name', coalesce(
      (select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = v.user_id order by m.created_at, m.id limit 1),
      'فرد من العيلة'));
  else
    -- البيت المربوط: بيوت مربوطة ببيت المستلم الأصلي، ومين فيها مسموح له وصاحي.
    select b.user_id, public.zad_urgent_linked_may(b.user_id, v.moment, v.facts) into v_to, v_link
      from public.family_members a
      join public.zad_family_links l
        on l.status = 'active' and (l.family_id = a.family_id or l.other_family_id = a.family_id)
      join public.family_members b
        on b.family_id = case when l.family_id = a.family_id then l.other_family_id else l.family_id end
     where a.user_id = v.user_id and b.user_id is not null and b.user_id <> v.user_id
       and public.zad_urgent_linked_may(b.user_id, v.moment, v.facts) = l.id
       and not public.zad_user_asleep(b.user_id)
     order by public.zad_user_active_recently(b.user_id) desc,
              (b.user_id in (l.invited_by, l.accepted_by)) desc, b.created_at, b.id
     limit 1;
    if v_to is null then return null; end if;
    v_facts := public.zad_urgent_linked_facts(v_to, v.moment, v.facts)
      || jsonb_build_object('relayed_from', v.user_id, 'linked', v_link);
  end if;

  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  values (v_to, v.moment, v_facts, v_key)
  on conflict (user_id, dedupe_key) do nothing;
  return v_to;
end $$;
revoke all on function public.zad_urgent_relay(uuid) from public, anon, authenticated;
grant execute on function public.zad_urgent_relay(uuid) to service_role;

-- وقت الإرسال: نسخة البيت التاني ليها فحص الرابط والموافقة بتاعته من تاني.
create or replace function public.zad_urgent_relay_relevant(p_viewer uuid, p_moment text, p_facts jsonb)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_urgent_relay_consented((p_facts ->> 'relayed_from')::uuid)
     and case when p_facts ? 'linked'
              then coalesce(public.zad_urgent_linked_may(p_viewer, p_moment, p_facts) = (p_facts ->> 'linked')::uuid, false)
              else public.zad_urgent_relay_may(p_viewer, p_moment, p_facts) end
     and public.zad_urgent_still_relevant((p_facts ->> 'relayed_from')::uuid, p_moment, p_facts);
$$;
revoke all on function public.zad_urgent_relay_relevant(uuid, text, jsonb) from public, anon, authenticated;
grant execute on function public.zad_urgent_relay_relevant(uuid, text, jsonb) to service_role;
