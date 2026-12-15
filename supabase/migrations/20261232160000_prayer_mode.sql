-- خطة ٤.٢٠ (أ): «وضع الصلاة» اختيار صريح (قرار المالك ١٤/١٢: مفيش سؤال عن الدين).
--   prayer.mode_set {on}   true | false | null (null = يتسأل تاني)
-- العمود boolean على zad_users (RLS زي ما هو: المالك بس)، والكتابة من الباب بس. null = لسه ماتسألش.
-- العقل مابيبادرش بتنبيه صلاة أو أذكار لو false صراحةً (null = لسه ماتسألش = السلوك الحالي).

alter table public.zad_users add column if not exists prayer_mode boolean;
comment on column public.zad_users.prayer_mode is
  '4.20: وضع الصلاة. null = لسه ماتسألش، true = مفعّل، false = مش دلوقتي. مفيش افتراض بالبلد.';

create or replace function public.zad_intent_prayer(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_on boolean;
  v_n int;
begin
  if p_kind <> 'prayer.mode_set' then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if not (p_payload ? 'on') or jsonb_typeof(p_payload -> 'on') not in ('boolean', 'null') then
    return jsonb_build_object('ok', false, 'reason', 'on_invalid');
  end if;
  v_on := (p_payload ->> 'on')::boolean;
  update public.zad_users set prayer_mode = v_on where id = p_uid;
  get diagnostics v_n = row_count;
  if v_n = 0 then
    return jsonb_build_object('ok', false, 'reason', 'user_not_found');
  end if;
  return jsonb_build_object('ok', true, 'row_id', p_uid, 'payload', jsonb_build_object('on', v_on));
end;
$fn$;
revoke all on function public.zad_intent_prayer(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

do $patch$
declare
  v_def text;
  v_new text;
  v_anchor constant text := 'elsif split_part(v_kind, ''.'', 1) = ''shopping'' then';
begin
  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  if position('zad_intent_prayer' in v_def) = 0 then
    v_new := replace(v_def, 'split_part(v_kind, ''.'', 1) not in (', 'split_part(v_kind, ''.'', 1) not in (''prayer'', ');
    v_new := replace(v_new, v_anchor,
      'elsif split_part(v_kind, ''.'', 1) = ''prayer'' then' || chr(10) ||
      '      v_res := public.zad_intent_prayer(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
      '    ' || v_anchor);
    if position('not in (''prayer'', ' in v_new) = 0 or position('zad_intent_prayer' in v_new) = 0 then
      raise exception 'zad_commit_intent: anchor not found for the prayer domain';
    end if;
    execute v_new;
  end if;

  if to_regprocedure('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)') is not null then
    v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
    if position('prayer.mode_set' in v_def) = 0 then
      v_new := replace(v_def, 'p_kind not in (', 'p_kind not in (''prayer.mode_set'', ');
      if position('prayer.mode_set' in v_new) = 0 then
        raise exception 'zad_commit_my_intent: anchor not found for prayer.mode_set';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;
