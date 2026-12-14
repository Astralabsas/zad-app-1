-- خطة ٣.١ب: كتابات التطبيق على وضع «مفلس» وتحدي التوفير تعدّي من الباب (البوت والتطبيق على طريق واحد).
--
--   mode.broke_set {on, ends_at?, cash_left?, daily_cap?, currency?, source?}
--       on=true: upsert على صف العميل (user_id)، started_at هو الوقت دلوقتي، ended_at يتمسح؛ ends_at لازم يبقى بعد دلوقتي.
--       on=false: ended_at = الوقت دلوقتي (من غير صف: مفيش حاجة تتقفل، والنتيجة ok).
--   savings.challenge_added   {id, started_on, length_days, daily_cap, currency?, source?}
--       id من العميل (uuid)؛ الإعادة بنفس الـid مابتعملش صف تاني. تحدي شغال تاني: challenge_already_active.
--   savings.challenge_updated {id, status:'abandoned'}   العميل مابيغيّرش غير الحالة (grant الجدول)، وهنا «ترك التحدي» بس.
--
-- نفس شرط RLS والـchecks بتوع الجدولين بالحرف (20260914009000 / 20260914010000): صف العميل نفسه بس، والعدادات بتبدأ بصفر
-- (الإدخال بيسيبها على الـdefault). الجدولين مش في قيد القاصر (20261232040000)، فمفيش قيد قاصر هنا.
-- الأنواع القديمة (goal.challenge_*) زي ما هي. تريجر العميل (20261232050000) سايبه: الاتنين يشتغلوا.
-- Dispatch: تعديل نصي على آخر تعريف لـzad_commit_intent وعلى غلاف الموبايل (الاتنين بيرفعوا لو المرساة مش موجودة).

create or replace function public.zad_intent_modes(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
  v_on boolean;
  v_ends timestamptz;
  v_cash numeric;
  v_cap numeric;
  v_currency text;
  v_source text;
  v_len int;
  v_started date;
  v_n int;
begin
  if p_kind not in ('mode.broke_set', 'savings.challenge_added', 'savings.challenge_updated') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  v_currency := nullif(p_payload ->> 'currency', '');
  if length(coalesce(v_currency, '')) > 10 then
    return jsonb_build_object('ok', false, 'reason', 'currency_invalid');
  end if;
  v_source := coalesce(nullif(p_payload ->> 'source', ''), 'app');
  if v_source not in ('app', 'voice', 'chat', 'telegram') then
    return jsonb_build_object('ok', false, 'reason', 'bad_payload');
  end if;

  if p_kind = 'mode.broke_set' then
    if jsonb_typeof(p_payload -> 'on') is distinct from 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'on_invalid');
    end if;
    v_on := (p_payload ->> 'on')::boolean;
    if not v_on then
      update public.zad_broke_mode set ended_at = now(), updated_at = now() where user_id = p_uid;
      return jsonb_build_object('ok', true, 'row_id', p_uid, 'payload', jsonb_build_object('row_id', p_uid, 'on', false));
    end if;
    begin
      v_ends := (p_payload ->> 'ends_at')::timestamptz;
      v_cash := nullif(p_payload ->> 'cash_left', '')::numeric;
      v_cap := nullif(p_payload ->> 'daily_cap', '')::numeric;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_shape');
    end;
    if v_ends is null or v_ends <= now() then
      return jsonb_build_object('ok', false, 'reason', 'ends_at_invalid');
    elsif v_cash < 0 or v_cap < 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_invalid');
    end if;
    insert into public.zad_broke_mode (user_id, started_at, ends_at, ended_at, cash_left, daily_cap, currency, source, updated_at)
    values (p_uid, now(), v_ends, null, v_cash, v_cap, v_currency, v_source, now())
    on conflict (user_id) do update set started_at = excluded.started_at, ends_at = excluded.ends_at, ended_at = null,
      cash_left = excluded.cash_left, daily_cap = excluded.daily_cap, currency = excluded.currency,
      source = excluded.source, updated_at = excluded.updated_at;
    return jsonb_build_object('ok', true, 'row_id', p_uid,
      'payload', jsonb_build_object('row_id', p_uid, 'on', true, 'ends_at', v_ends, 'cash_left', v_cash, 'daily_cap', v_cap));
  end if;

  begin
    v_id := (p_payload ->> 'id')::uuid;
  exception when others then
    v_id := null;
  end;
  if v_id is null then
    return jsonb_build_object('ok', false, 'reason', 'challenge_id_invalid');
  end if;

  if p_kind = 'savings.challenge_updated' then
    if p_payload ->> 'status' is distinct from 'abandoned' then
      return jsonb_build_object('ok', false, 'reason', 'status_invalid');
    end if;
    update public.zad_savings_challenges set status = 'abandoned', updated_at = now() where id = v_id and user_id = p_uid;
    get diagnostics v_n = row_count;
    if v_n = 0 then
      return jsonb_build_object('ok', false, 'reason', 'challenge_not_found');
    end if;
    return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', jsonb_build_object('row_id', v_id, 'after', 'abandoned'));
  end if;

  -- savings.challenge_added
  begin
    v_len := (p_payload ->> 'length_days')::int;
    v_cap := (p_payload ->> 'daily_cap')::numeric;
    v_started := (p_payload ->> 'started_on')::date;
  exception when others then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end;
  if v_len is null or v_len not between 7 and 90 then
    return jsonb_build_object('ok', false, 'reason', 'challenge_length_invalid');
  elsif v_cap is null or v_cap < 0 then
    return jsonb_build_object('ok', false, 'reason', 'challenge_cap_invalid');
  elsif v_started is null then
    return jsonb_build_object('ok', false, 'reason', 'challenge_date_invalid');
  end if;
  begin
    insert into public.zad_savings_challenges (id, user_id, started_on, length_days, daily_cap, currency, source)
    values (v_id, p_uid, v_started, v_len, v_cap, v_currency, v_source)
    on conflict (id) do nothing;
    get diagnostics v_n = row_count;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'reason', 'challenge_already_active');
  end;
  if v_n = 0 and not exists (select 1 from public.zad_savings_challenges c where c.id = v_id and c.user_id = p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'challenge_not_found');
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_id,
    'payload', jsonb_build_object('row_id', v_id, 'length_days', v_len, 'daily_cap', v_cap));
end;
$fn$;
revoke all on function public.zad_intent_modes(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

do $patch$
declare
  v_def text;
  v_new text;
  v_anchor constant text := 'elsif split_part(v_kind, ''.'', 1) = ''shopping'' then';
begin
  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  if position('zad_intent_modes' in v_def) = 0 then
    v_new := replace(v_def, 'split_part(v_kind, ''.'', 1) not in (', 'split_part(v_kind, ''.'', 1) not in (''mode'', ''savings'', ');
    v_new := replace(v_new, v_anchor,
      'elsif split_part(v_kind, ''.'', 1) in (''mode'', ''savings'') then' || chr(10) ||
      '      v_res := public.zad_intent_modes(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
      '    ' || v_anchor);
    if position('not in (''mode'', ''savings'', ' in v_new) = 0 or position('zad_intent_modes' in v_new) = 0 then
      raise exception 'zad_commit_intent: anchor not found for the modes domain';
    end if;
    execute v_new;
  end if;

  -- غلاف الموبايل (مش موجود في سلسلة تست الباب لوحده).
  if to_regprocedure('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)') is not null then
    v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
    if position('mode.broke_set' in v_def) = 0 then
      v_new := replace(v_def, 'p_kind not in (',
        'p_kind not in (''mode.broke_set'', ''savings.challenge_added'', ''savings.challenge_updated'', ');
      if position('mode.broke_set' in v_new) = 0 then
        raise exception 'zad_commit_my_intent: anchor not found for the modes kinds';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;
