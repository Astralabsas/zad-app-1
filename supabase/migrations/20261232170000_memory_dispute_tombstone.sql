-- خطة ٣.٤: «مش صح» في الشات بتصحّح الحقيقة أو تسحبها من الباب، والغلط ماتتقالش تاني.
--
--   memory.fact_disputed {id, note?}  من الباب (zad_commit_intent): من غير note = الحقيقة بتتشال، ومعاها note = النص الجديد بدل القديم
--                                     في نفس الصف. في الحالتين النص القديم بيتسجّل في zad_memory_tombstone فـzad_memory_upsert
--                                     مايرجّعوش (الاستخلاص الليلي ولا الشات) لمدة ١٨٠ يوم، ويرجع 'retired'.
-- والثغرة المعروفة: zad_memory_resolve_conflict وzad_memory_replace_single كانوا بيكتبوا فوق الحقيقة المجمّدة؛ دلوقتي الأولى
-- بترفض ('frozen') والتانية بتسيب الصف زي ما هو. مفيش مسح مباشر من الجدول: الكتابة كلها من الباب، والجدول الجديد للقراية فقط.
-- الرجوع: revert الملف ده (الدوال بترجع لتعريفها السابق بمايجريشن عكسية)، وdrop table zad_memory_tombstone بعد ما upsert يتشال منه الشرط.

create table if not exists public.zad_memory_tombstone (
  user_id uuid not null references auth.users(id) on delete cascade,
  note_key text not null check (char_length(note_key) between 1 and 400),
  reason text not null default 'disputed',
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '180 days',
  primary key (user_id, note_key)
);
alter table public.zad_memory_tombstone enable row level security;
drop policy if exists tombstone_owner_read on public.zad_memory_tombstone;
create policy tombstone_owner_read on public.zad_memory_tombstone for select using ((select auth.uid()) = user_id);
revoke all on public.zad_memory_tombstone from public, anon, authenticated;
grant select on public.zad_memory_tombstone to authenticated;
grant select, insert, update, delete on public.zad_memory_tombstone to service_role;

-- العميل قال الحقيقة بنفسه (أو أكّدها) ⇒ الشاهد بيتشال قبل الحفظ؛ الشاهد بيمنع استخلاص زاد وبس.
create or replace function public.zad_memory_tombstone_clear(p_user uuid, p_note text)
returns boolean
language sql
security definer
set search_path = public
as $fn$
  with d as (delete from public.zad_memory_tombstone where user_id = p_user and note_key = left(lower(btrim(p_note)), 400) returning 1)
  select exists (select 1 from d);
$fn$;
revoke all on function public.zad_memory_tombstone_clear(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_memory_tombstone_clear(uuid, text) to service_role;

create or replace function public.zad_intent_memory(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
  v_note text;
  v_old text;
  v_n int;
begin
  if p_kind not in ('memory.fact_corrected', 'memory.fact_frozen', 'memory.fact_deleted', 'memory.fact_disputed') then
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

  if p_kind = 'memory.fact_disputed' then
    v_note := nullif(btrim(coalesce(p_payload ->> 'note', '')), '');
    if v_note is not null and (char_length(v_note) < 2 or char_length(v_note) > 400) then
      return jsonb_build_object('ok', false, 'reason', 'note_invalid');
    end if;
    select note into v_old from public.zad_memory where id = v_id and user_id = p_uid;
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'fact_not_found');
    end if;
    insert into public.zad_memory_tombstone (user_id, note_key, reason)
    values (p_uid, left(lower(btrim(v_old)), 400), case when v_note is null then 'retired' else 'corrected' end)
    on conflict (user_id, note_key) do update set created_at = now(), expires_at = now() + interval '180 days';
    if v_note is null then
      delete from public.zad_memory where id = v_id and user_id = p_uid;
    else
      update public.zad_memory
         set note = v_note, changed_at = now(), last_seen = now(), embedding = null,
             confidence = greatest(confidence, 0.95)
       where id = v_id and user_id = p_uid;
    end if;
    return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', jsonb_build_object('row_id', v_id));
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

-- patch للدوال الحية (تعديل نصي على آخر تعريف، بيرفع لو المرساة مش موجودة). idempotent.
do $patch$
declare
  v_def text;
  v_new text;
begin
  -- الغلط اللي اتسحب ماينفعش يترجّع من الاستخلاص ولا من الشات.
  if to_regprocedure('public.zad_memory_upsert(uuid, text, text, real, uuid, timestamptz)') is not null then
    v_def := pg_get_functiondef('public.zad_memory_upsert(uuid, text, text, real, uuid, timestamptz)'::regprocedure);
    if position('zad_memory_tombstone' in v_def) = 0 then
      v_new := replace(v_def, 'if v_id is not null and v_sim >= 0.6 then',
        'if exists (select 1 from public.zad_memory_tombstone t where t.user_id = p_user and t.note_key = left(lower(btrim(p_note)), 400) and t.expires_at > now()) then' || chr(10) ||
        '    return ''retired'';' || chr(10) ||
        '  end if;' || chr(10) ||
        '  if v_id is not null and v_sim >= 0.6 then');
      if position('zad_memory_tombstone' in v_new) = 0 then
        raise exception 'zad_memory_upsert: anchor not found for the tombstone guard';
      end if;
      execute v_new;
    end if;
  end if;

  -- التعارض: الحقيقة المجمّدة ماتتقفلش تلقائياً.
  if to_regprocedure('public.zad_memory_resolve_conflict(uuid, uuid, text, text, real)') is not null then
    v_def := pg_get_functiondef('public.zad_memory_resolve_conflict(uuid, uuid, text, text, real)'::regprocedure);
    if position('and frozen' in v_def) = 0 then
      v_new := replace(v_def, 'insert into public.zad_memory(user_id, scope, note, confidence, member_id)',
        'if exists (select 1 from public.zad_memory where id = p_old_id and user_id = p_user and frozen) then' || chr(10) ||
        '    return jsonb_build_object(''ok'', false, ''reason'', ''frozen'');' || chr(10) ||
        '  end if;' || chr(10) ||
        '  insert into public.zad_memory(user_id, scope, note, confidence, member_id)');
      if position('and frozen' in v_new) = 0 then
        raise exception 'zad_memory_resolve_conflict: anchor not found for the frozen guard';
      end if;
      execute v_new;
    end if;
  end if;

  -- النسخة الواحدة: لو الصف الحالي مجمّد بيرجع نفس الـid من غير ما يتلمس.
  if to_regprocedure('public.zad_memory_replace_single(uuid, text, text, real)') is not null then
    v_def := pg_get_functiondef('public.zad_memory_replace_single(uuid, text, text, real)'::regprocedure);
    if position('and frozen' in v_def) = 0 then
      v_new := replace(v_def, 'if v_id is null then',
        'if v_id is not null and exists (select 1 from public.zad_memory where id = v_id and frozen) then' || chr(10) ||
        '    return v_id;' || chr(10) ||
        '  end if;' || chr(10) ||
        '  if v_id is null then');
      if position('and frozen' in v_new) = 0 then
        raise exception 'zad_memory_replace_single: anchor not found for the frozen guard';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;
