-- خطة ٣.٤ و٣.٧: «زاد عارف عني إيه»: تصحيح الحقيقة وتجميدها ومسحها من الباب.
--
-- الموجود: valid_from (من إمتى) وsuperseded_by وvalid_until وpaused_until؛ والمسح كان insert/delete مباشر من التطبيق.
-- الناقص: changed_at (آخر مرة العميل صحّح فيها نص الحقيقة) وfrozen (محدش يكتب فوقها تلقائياً).
--
--   memory.fact_corrected {id, note}   النص الجديد بدل القديم في نفس الصف (مفيش نسخة قديمة بتفضل في القراية)،
--                                       changed_at = دلوقتي، والـembedding بيتمسح (بيتعاد من العقل)، والثقة ٠٫٩٥: العميل قالها.
--   memory.fact_frozen {id, frozen}    true/false. المجمّدة بتتقرا عادي، بس zad_memory_upsert مابيقوّيهاش ولا بيغيّر نصها
--                                       ('frozen')؛ العميل لسه يصحّحها أو يمسحها بإيده.
--   memory.fact_deleted {id}           الصف بيتمسح (الروابط والإشارات بتتمسح معاه بالـcascade). مابقاش في أي قراية للعقل.
-- كلها على صفوف العميل نفسه بس (user_id = الـJWT/الباب): حقيقة حد تاني = fact_not_found. مفيش توسيع لأي صلاحية:
-- سياسة RLS على zad_memory زي ما هي.
-- Dispatch: تعديل نصي على آخر تعريف لـzad_commit_intent وغلاف الموبايل (بيرفعوا لو المرساة مش موجودة).

alter table public.zad_memory
  add column if not exists changed_at timestamptz,
  add column if not exists frozen boolean not null default false;

comment on column public.zad_memory.changed_at is
  '3.7: آخر مرة العميل صحّح فيها نص الحقيقة من الباب. null = ماتصحّحتش. «من إمتى» = valid_from.';
comment on column public.zad_memory.frozen is
  '3.7: العميل جمّدها: مستعملة في الرد بس zad_memory_upsert مايقوّيهاش ولا يغيّر نصها.';

create or replace function public.zad_intent_memory(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
  v_note text;
  v_n int;
begin
  if p_kind not in ('memory.fact_corrected', 'memory.fact_frozen', 'memory.fact_deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  begin
    v_id := (p_payload ->> 'id')::uuid;
  exception when others then
    v_id := null;
  end;
  if v_id is null then
    return jsonb_build_object('ok', false, 'reason', 'fact_id_invalid');
  end if;

  if p_kind = 'memory.fact_corrected' then
    v_note := btrim(coalesce(p_payload ->> 'note', ''));
    if char_length(v_note) < 2 or char_length(v_note) > 400 then
      return jsonb_build_object('ok', false, 'reason', 'note_invalid');
    end if;
    update public.zad_memory
       set note = v_note, changed_at = now(), last_seen = now(), embedding = null,
           confidence = greatest(confidence, 0.95)
     where id = v_id and user_id = p_uid;
  elsif p_kind = 'memory.fact_frozen' then
    if jsonb_typeof(p_payload -> 'frozen') is distinct from 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'frozen_invalid');
    end if;
    update public.zad_memory set frozen = (p_payload ->> 'frozen')::boolean where id = v_id and user_id = p_uid;
  else
    delete from public.zad_memory where id = v_id and user_id = p_uid;
  end if;
  get diagnostics v_n = row_count;
  if v_n = 0 then
    return jsonb_build_object('ok', false, 'reason', 'fact_not_found');
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', jsonb_build_object('row_id', v_id));
end;
$fn$;
revoke all on function public.zad_intent_memory(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

do $patch$
declare
  v_def text;
  v_new text;
  v_anchor constant text := 'elsif split_part(v_kind, ''.'', 1) = ''shopping'' then';
begin
  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  if position('zad_intent_memory' in v_def) = 0 then
    v_new := replace(v_def, 'split_part(v_kind, ''.'', 1) not in (', 'split_part(v_kind, ''.'', 1) not in (''memory'', ');
    v_new := replace(v_new, v_anchor,
      'elsif split_part(v_kind, ''.'', 1) = ''memory'' then' || chr(10) ||
      '      v_res := public.zad_intent_memory(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
      '    ' || v_anchor);
    if position('not in (''memory'', ' in v_new) = 0 or position('zad_intent_memory' in v_new) = 0 then
      raise exception 'zad_commit_intent: anchor not found for the memory domain';
    end if;
    execute v_new;
  end if;

  if to_regprocedure('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)') is not null then
    v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
    if position('memory.fact_corrected' in v_def) = 0 then
      v_new := replace(v_def, 'p_kind not in (',
        'p_kind not in (''memory.fact_corrected'', ''memory.fact_frozen'', ''memory.fact_deleted'', ');
      if position('memory.fact_corrected' in v_new) = 0 then
        raise exception 'zad_commit_my_intent: anchor not found for the memory kinds';
      end if;
      execute v_new;
    end if;
  end if;

  -- المجمّدة: التقوية والكتابة فوقها بتقف ('frozen'). لو الدالة مش موجودة (سكراتش بدون سلسلة الذاكرة) مفيش حاجة تتعدّل.
  if to_regprocedure('public.zad_memory_upsert(uuid, text, text, real, uuid, timestamptz)') is not null then
    v_def := pg_get_functiondef('public.zad_memory_upsert(uuid, text, text, real, uuid, timestamptz)'::regprocedure);
    if position('and frozen' in v_def) = 0 then
      v_new := replace(v_def, 'if v_id is not null and v_sim >= 0.6 then',
        'if v_id is not null and v_sim >= 0.6 then' || chr(10) ||
        '    if exists (select 1 from public.zad_memory where id = v_id and frozen) then' || chr(10) ||
        '      return ''frozen'';' || chr(10) ||
        '    end if;');
      if position('and frozen' in v_new) = 0 then
        raise exception 'zad_memory_upsert: anchor not found for the frozen guard';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;
