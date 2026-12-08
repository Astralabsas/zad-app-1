-- رجوع يدوي لـ20261231890000: يشيل النوعين من الباب والغلاف ودالة المجال. الصفوف اللي اتضافت والعمود relation بيفضلوا
-- (مسحهم قرار منفصل: alter table public.zad_household_members drop column relation;).
do $patch$
declare
  v_def text;
begin
  v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
  execute replace(v_def, '''household.person_added'', ''household.person_removed'', ', '');

  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  v_def := replace(v_def, 'not in (''household'', ', 'not in (');
  v_def := replace(v_def,
    'if split_part(v_kind, ''.'', 1) = ''household'' then' || chr(10) ||
    '      v_res := public.zad_intent_household(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
    '    elsif ', 'if ');
  if position('zad_intent_household' in v_def) > 0 then
    raise exception 'rollback: the household branch is still in zad_commit_intent';
  end if;
  execute v_def;
end $patch$;

drop function if exists public.zad_intent_household(uuid, text, jsonb, timestamptz);
