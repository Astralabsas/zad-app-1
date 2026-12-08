-- خطة v2 بند ١.٢: أفراد البيت اللي مالهمش حساب بيتضافوا من الباب الوحيد، بكلام العميل نفسه وبعد تأكيده.
--
--   household.person_added   {name, relation, age | birth_year}   صف شخص في zad_household_members (لصاحبه بس، RLS).
--   household.person_removed {member_id}                          يتأرشف ويتمسح اسمه وسنة ميلاده وصلته.
--
-- مفيش تخمين: الاسم والصلة والعمر الثلاثة لازمين، والنوع (child/adult) من العمر بس. حساب القاصر مايضيفش.
-- صف «أنا» وصفوف مزامنة العيلة (20261231870000) مابتتلمسش من هنا. اسم موجود = رفض، مش تعديل.
-- الحدث في zad_events من غير الاسم والعمر، عشان المسح يبقى مسح فعلاً (الدفتر مابيتعدلش).
-- المستهلك: كارت «مين معاك في البيت» في Flutter، وأداة add_household_person في zad-brain.
-- الرجوع: supabase/deferred/20261231890000_household_person_door_rollback.sql

alter table public.zad_household_members add column if not exists relation text;
alter table public.zad_household_members drop constraint if exists zad_household_members_relation_known;
alter table public.zad_household_members add constraint zad_household_members_relation_known
  check (relation is null or relation in
    ('spouse', 'son', 'daughter', 'father', 'mother', 'brother', 'sister', 'grandfather', 'grandmother', 'other'));

create or replace function public.zad_intent_household(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_name text := btrim(regexp_replace(coalesce(p_payload ->> 'name', ''), '\s+', ' ', 'g'));
  v_relation text := p_payload ->> 'relation';
  v_this_year int := extract(year from now())::int;
  v_year int;
  v_age int;
  v_row public.zad_household_members%rowtype;
  v_id uuid;
begin
  if p_kind not in ('household.person_added', 'household.person_removed') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if public.zad_is_minor_user(p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'child_account');
  end if;

  if p_kind = 'household.person_removed' then
    begin
      select * into v_row from public.zad_household_members
       where id = (p_payload ->> 'member_id')::uuid and user_id = p_uid and archived_at is null for update;
    exception when invalid_text_representation then
      v_row := null;
    end;
    if v_row.id is null or v_row.kind = 'self' then
      return jsonb_build_object('ok', false, 'reason', 'member_not_found');
    end if;
    if v_row.synced_from_family or v_row.family_member_id is not null then
      return jsonb_build_object('ok', false, 'reason', 'person_from_family');
    end if;
    update public.zad_household_members
       set archived_at = now(), display_name = 'فرد سابق', birth_year = null, relation = null
     where id = v_row.id;
    return jsonb_build_object('ok', true, 'row_id', v_row.id, 'payload', jsonb_build_object('row_id', v_row.id));
  end if;

  if length(v_name) not between 1 and 40 then
    return jsonb_build_object('ok', false, 'reason', 'person_name_invalid');
  end if;
  if v_relation is null or v_relation not in
      ('spouse', 'son', 'daughter', 'father', 'mother', 'brother', 'sister', 'grandfather', 'grandmother', 'other') then
    return jsonb_build_object('ok', false, 'reason', 'relation_invalid');
  end if;
  begin
    v_year := (p_payload ->> 'birth_year')::int;
    v_age := (p_payload ->> 'age')::int;
  exception when others then
    return jsonb_build_object('ok', false, 'reason', 'age_invalid');
  end;
  v_year := coalesce(v_year, v_this_year - v_age);
  if v_year is null or v_year not between v_this_year - 120 and v_this_year then
    return jsonb_build_object('ok', false, 'reason', 'age_invalid');
  end if;

  -- طلبين مع بعض لنفس الحساب: واحد ورا التاني، عشان فحص الاسم والسقف مايتعدّاش.
  perform pg_advisory_xact_lock(hashtextextended('household_person:' || p_uid::text, 0));
  if exists (select 1 from public.zad_household_members
              where user_id = p_uid and archived_at is null
                and translate(lower(btrim(display_name)), 'أإآىة', 'ااايه') = translate(lower(v_name), 'أإآىة', 'ااايه')) then
    return jsonb_build_object('ok', false, 'reason', 'person_exists');
  end if;
  if (select count(*) from public.zad_household_members where user_id = p_uid and archived_at is null) >= 30 then
    return jsonb_build_object('ok', false, 'reason', 'too_many_persons');
  end if;

  insert into public.zad_household_members (user_id, display_name, kind, birth_year, relation)
  values (p_uid, v_name, case when v_this_year - v_year < 18 then 'child' else 'adult' end, v_year, v_relation)
  returning id into v_id;
  return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', jsonb_build_object('row_id', v_id));
end;
$fn$;
revoke all on function public.zad_intent_household(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- الباب والغلاف: تعديل نصي على آخر تعريف (نفس طريقة 20261221000000).
do $patch$
declare
  v_def text;
  v_new text;
begin
  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  if position('zad_intent_household' in v_def) = 0 then
    v_new := replace(v_def, 'split_part(v_kind, ''.'', 1) not in (', 'split_part(v_kind, ''.'', 1) not in (''household'', ');
    v_new := replace(v_new, 'if split_part(v_kind, ''.'', 1) = ''inventory'' then',
      'if split_part(v_kind, ''.'', 1) = ''household'' then' || chr(10) ||
      '      v_res := public.zad_intent_household(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
      '    elsif split_part(v_kind, ''.'', 1) = ''inventory'' then');
    if position('not in (''household'', ' in v_new) = 0 or position('zad_intent_household' in v_new) = 0 then
      raise exception 'zad_commit_intent: anchor not found for the household domain';
    end if;
    execute v_new;
  end if;

  v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
  if position('household.person_added' in v_def) = 0 then
    v_new := replace(v_def, 'p_kind not in (', 'p_kind not in (''household.person_added'', ''household.person_removed'', ');
    if position('household.person_added' in v_new) = 0 then
      raise exception 'zad_commit_my_intent: anchor not found for the household kinds';
    end if;
    execute v_new;
  end if;
end $patch$;
