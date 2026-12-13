-- 2.3 رقم الشخص في كل مكان فيه اسم شخص، وترقيم أيام الأسبوع واحد (عقد: docs/agent/design/2.1-person-household.md، خطوتا ٢ و٣).
-- الشريحة ١ ضافت الأعمدة والملء بس؛ مفيش تريجر بيحسب person_id من النص. فبعد الملء أي صف جديد أو متعدّل كان بيفضل من غير رقم.
--   * تريجر واحد لكل جدول نص حر (for_person / person / holder): الإدخال بيملا person_id لو فاضي، وتعديل النص بيعيد الحساب
--     (غموض ⇐ null). تعديل person_id لوحده (الدمج) مابيشغّلش التريجر.
--   * family_chores.person_id (جديد): مهمة تجديد دوا ⇐ شخص الدوا، وإلا شخص المسؤول عن المهمة. تريجر + ملء.
--   * zad_person_merge_resolve (بنفس جسم #1161) بيحوّل family_chores كمان.
--   * الأيام: zad_school_timetable.weekday_iso وzad_family_zones.alert_days_iso أعمدة مولّدة (١ = الاثنين … ٧ = الأحد).
--     الأعمدة القديمة ٠..٦ زي ما هي (الموبايل لسه بيكتب بيها).
-- الرجوع: drop للتريجرات والأعمدة المولّدة وعمود family_chores.person_id، وإعادة تعريف الدالة من 20261232000000.

create or replace function public.zad_person_text_trigger()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_new jsonb := to_jsonb(new);
  v_txt text := v_new ->> tg_argv[1];
begin
  if tg_op = 'UPDATE' then
    if v_txt is not distinct from (to_jsonb(old) ->> tg_argv[1]) then return new; end if;
    new.person_id := null;
  end if;
  if new.person_id is null then
    new.person_id := public.zad_person_resolve_text((v_new ->> tg_argv[0])::uuid, v_txt);
  end if;
  return new;
end;
$$;
revoke all on function public.zad_person_text_trigger() from public, anon, authenticated;

drop trigger if exists zad_transactions_person_text on public.zad_transactions;
create trigger zad_transactions_person_text before insert or update of for_person on public.zad_transactions
  for each row execute function public.zad_person_text_trigger('user_id', 'for_person');
drop trigger if exists zad_pharmacy_items_person_text on public.zad_pharmacy_items;
create trigger zad_pharmacy_items_person_text before insert or update of for_person on public.zad_pharmacy_items
  for each row execute function public.zad_person_text_trigger('user_id', 'for_person');
drop trigger if exists zad_school_timetable_person_text on public.zad_school_timetable;
create trigger zad_school_timetable_person_text before insert or update of person on public.zad_school_timetable
  for each row execute function public.zad_person_text_trigger('user_id', 'person');
drop trigger if exists zad_documents_person_text on public.zad_documents;
create trigger zad_documents_person_text before insert or update of holder on public.zad_documents
  for each row execute function public.zad_person_text_trigger('user_id', 'holder');
drop trigger if exists zad_relative_care_person_text on public.zad_relative_care;
create trigger zad_relative_care_person_text before insert or update of person on public.zad_relative_care
  for each row execute function public.zad_person_text_trigger('owner_id', 'person');

-- ── المهام ───────────────────────────────────────────────────────────────────

alter table public.family_chores add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
create index if not exists family_chores_person on public.family_chores (person_id) where person_id is not null;

create or replace function public.zad_family_chores_person()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.person_id := coalesce(
    (select i.person_id from public.zad_pharmacy_items i where new.source_kind = 'medicine_refill' and i.id = new.source_ref),
    (select m.person_id from public.family_members m where m.id = new.assigned_to));
  return new;
end;
$$;
revoke all on function public.zad_family_chores_person() from public, anon, authenticated;
drop trigger if exists zad_family_chores_person on public.family_chores;
create trigger zad_family_chores_person before insert or update of assigned_to, source_ref on public.family_chores
  for each row execute function public.zad_family_chores_person();

update public.family_chores c
   set person_id = coalesce(
     (select i.person_id from public.zad_pharmacy_items i where c.source_kind = 'medicine_refill' and i.id = c.source_ref),
     (select m.person_id from public.family_members m where m.id = c.assigned_to))
 where c.person_id is null;

-- ── الدمج بيحوّل المهام كمان (باقي الجسم زي 20261232000000 بالظبط) ───────────────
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
  update public.family_chores set person_id = v_keep where person_id = v_drop;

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

-- ── أيام الأسبوع: توأم ISO مولّد (١ = الاثنين … ٧ = الأحد) ─────────────────────────

create or replace function public.zad_dow_to_iso(p_dow smallint[])
returns smallint[] language sql immutable set search_path = public as $$
  select coalesce(array_agg((case when d = 0 then 7 else d end)::smallint order by case when d = 0 then 7 else d end), '{}'::smallint[]) from unnest(p_dow) d
$$;

alter table public.zad_school_timetable
  add column if not exists weekday_iso smallint generated always as (case when weekday = 0 then 7 else weekday end::smallint) stored;
alter table public.zad_family_zones
  add column if not exists alert_days_iso smallint[] generated always as (public.zad_dow_to_iso(alert_days)) stored;
