-- 2.2 شريحة ٢: أدمن البيت يحسم اقتراحات «نفس الشخص؟» (عقد: docs/agent/design/2.1-person-household.md).
-- دمج: بنخلي الشخص الأقدم (أو اللي عنده حساب) وبنأرشف التاني ونحوّل كل person_id عليه. رفض: بنسجّل «مش نفس الشخص».
-- مفيش أعمدة جديدة: الجدول فيه decided_at وdecision. مفيش كتابة في zad_events (سجل الشريحة ١ ماكانش بيكتب فيه).
-- الرجوع: drop للدالة. دمج اتعمل ماينفعش يتفك أوتوماتيك (الصفوف اتحوّلت)؛ الشخص المؤرشف باقي في الجدول.

create or replace function public.zad_person_merge_resolve(p_suggestion_id uuid, p_accept boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  s public.zad_person_merge_suggestions%rowtype;
  pa public.zad_persons%rowtype;
  pb public.zad_persons%rowtype;
  v_keep uuid;
  v_drop uuid;
  o public.zad_person_merge_suggestions%rowtype;
  v_other uuid;
  v_lo uuid;
  v_hi uuid;
begin
  select * into s from public.zad_person_merge_suggestions where id = p_suggestion_id for update;
  if not found or not public.zad_is_family_admin(s.household_id) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;

  -- اتحسم قبل كده: نفس النتيجة من غير تغيير.
  if s.decided_at is not null then
    return jsonb_build_object('status', s.decision, 'suggestion_id', s.id, 'already', true);
  end if;

  if not p_accept then
    update public.zad_person_merge_suggestions set decided_at = now(), decision = 'kept_separate' where id = s.id;
    return jsonb_build_object('status', 'kept_separate', 'suggestion_id', s.id, 'already', false);
  end if;

  select * into pa from public.zad_persons where id = s.person_a for update;
  select * into pb from public.zad_persons where id = s.person_b for update;
  -- أحد الشخصين اتأرشف (سابوا البيت مثلاً): الاقتراح باطل، مابندمجش.
  if pa.id is null or pb.id is null or pa.archived_at is not null or pb.archived_at is not null then
    update public.zad_person_merge_suggestions set decided_at = now(), decision = 'kept_separate' where id = s.id;
    return jsonb_build_object('status', 'kept_separate', 'suggestion_id', s.id, 'already', false, 'stale', true);
  end if;
  if pa.linked_user_id is not null and pb.linked_user_id is not null then
    raise exception 'two_linked_persons' using errcode = 'P0001';
  end if;

  if pa.linked_user_id is not null then v_keep := pa.id; v_drop := pb.id;
  elsif pb.linked_user_id is not null then v_keep := pb.id; v_drop := pa.id;
  elsif (pa.created_at, pa.id) <= (pb.created_at, pb.id) then v_keep := pa.id; v_drop := pb.id;
  else v_keep := pb.id; v_drop := pa.id;
  end if;

  update public.family_members set person_id = v_keep where person_id = v_drop;
  update public.zad_household_members set person_id = v_keep where person_id = v_drop;
  update public.zad_transactions set person_id = v_keep where person_id = v_drop;
  update public.zad_pharmacy_items set person_id = v_keep where person_id = v_drop;
  update public.zad_school_timetable set person_id = v_keep where person_id = v_drop;
  update public.zad_documents set person_id = v_keep where person_id = v_drop;
  update public.zad_relative_care set person_id = v_keep where person_id = v_drop;

  -- العلاقات: المفتاح (viewer, person) وviewer <> person. اللي هيتكرر أو يبقى علاقة بنفسه بيتمسح.
  delete from public.zad_person_relations
   where (viewer_person_id = v_drop and person_id = v_keep) or (viewer_person_id = v_keep and person_id = v_drop);
  delete from public.zad_person_relations r
   where r.viewer_person_id = v_drop
     and exists (select 1 from public.zad_person_relations k
                  where k.viewer_person_id = v_keep and k.person_id = r.person_id);
  update public.zad_person_relations set viewer_person_id = v_keep where viewer_person_id = v_drop;
  delete from public.zad_person_relations r
   where r.person_id = v_drop
     and exists (select 1 from public.zad_person_relations k
                  where k.viewer_person_id = r.viewer_person_id and k.person_id = v_keep);
  update public.zad_person_relations set person_id = v_keep where person_id = v_drop;

  -- اقتراحات تانية مفتوحة على الشخص المحذوف بتتنقل للباقي (أو بتتمسح لو بقت مكررة أو على نفسه).
  for o in select * from public.zad_person_merge_suggestions
            where id <> s.id and decided_at is null and (person_a = v_drop or person_b = v_drop) for update loop
    v_other := case when o.person_a = v_drop then o.person_b else o.person_a end;
    v_lo := least(v_other, v_keep);
    v_hi := greatest(v_other, v_keep);
    if v_other = v_keep or exists (select 1 from public.zad_person_merge_suggestions x
                                    where x.person_a = v_lo and x.person_b = v_hi and x.id <> o.id) then
      delete from public.zad_person_merge_suggestions where id = o.id;
    else
      update public.zad_person_merge_suggestions set person_a = v_lo, person_b = v_hi where id = o.id;
    end if;
  end loop;

  update public.zad_persons set archived_at = coalesce(archived_at, now()), name_key = null where id = v_drop;
  update public.zad_person_merge_suggestions set decided_at = now(), decision = 'merged' where id = s.id;
  return jsonb_build_object('status', 'merged', 'suggestion_id', s.id, 'already', false,
                            'kept_person_id', v_keep, 'dropped_person_id', v_drop);
end;
$$;
revoke all on function public.zad_person_merge_resolve(uuid, boolean) from public, anon;
grant execute on function public.zad_person_merge_resolve(uuid, boolean) to authenticated, service_role;

-- القايمة اللي بيشوفها الأدمن: الاقتراحات المفتوحة بأسماء الاتنين (أسماء الأشخاص بتوع غيره مش مقروءة له بالـRLS،
-- وده قصد الاقتراح: الأدمن يحسم). لغير الأدمن مفيش حاجة.
create or replace function public.zad_person_merge_open()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_h uuid := public.zad_person_household(auth.uid());
begin
  if v_h is null or not public.zad_is_family_admin(v_h) then return '[]'::jsonb; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', s.id, 'name_a', a.display_name, 'name_b', b.display_name)
                     order by s.created_at, s.id)
      from public.zad_person_merge_suggestions s
      join public.zad_persons a on a.id = s.person_a
      join public.zad_persons b on b.id = s.person_b
     where s.household_id = v_h and s.decided_at is null
       and a.archived_at is null and b.archived_at is null), '[]'::jsonb);
end;
$$;
revoke all on function public.zad_person_merge_open() from public, anon;
grant execute on function public.zad_person_merge_open() to authenticated, service_role;
