-- 3.4: نسخ مصغّرة من zad_memory_resolve_conflict وzad_memory_replace_single بنفس مراسي الـpatch في 20261232170000. بعد memory_fact_door_scaffold و20261232130000. Scratch بس.
\set ON_ERROR_STOP on
alter table public.zad_memory add column if not exists member_id uuid;

create function public.zad_memory_resolve_conflict(p_user uuid, p_old_id uuid, p_scope text, p_note text, p_conf real default 0.6)
returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp' as $function$
declare
  v_new_id uuid;
  v_member uuid;
begin
  select member_id into v_member from public.zad_memory where id = p_old_id and user_id = p_user;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'unknown_note');
  end if;

  insert into public.zad_memory(user_id, scope, note, confidence, member_id)
  values (p_user, p_scope, p_note, coalesce(p_conf, 0.6), v_member)
  returning id into v_new_id;

  update public.zad_memory set superseded_by = v_new_id, valid_until = now() where id = p_old_id;
  return jsonb_build_object('ok', true, 'new_id', v_new_id, 'old_id', p_old_id);
end
$function$;

create function public.zad_memory_replace_single(p_user uuid, p_scope text, p_note text, p_confidence real)
returns uuid language plpgsql security definer set search_path = public as $fn$
declare
  v_id uuid;
begin
  select id into v_id from public.zad_memory where user_id = p_user and scope = p_scope order by created_at desc, id desc limit 1;
  if v_id is null then
    insert into public.zad_memory (user_id, scope, note, confidence) values (p_user, p_scope, p_note, p_confidence) returning id into v_id;
  else
    update public.zad_memory set note = p_note, confidence = p_confidence where id = v_id;
  end if;
  return v_id;
end;
$fn$;
