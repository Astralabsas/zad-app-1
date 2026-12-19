-- «بتفرج على الإعلان ومابيجيش محاولات» (المالك ١٣/١٢): على الإنتاج ٣ إيصالات SSV و٣ منح في ١٤ يوم، كلهم kind = null
-- (WatchAdButton() في الـpaywall وألعاب الحيوان من غير kind)، فالسيرفر كان بيطلع سلّم الشات حتى لو اللي خلص صوت أو نص.
-- دلوقتي kind = null: لو الرسايل لسه فيها (chat_left > 0) ونص اليوم (UTC) ≥ ٤٠ من غير text_bonus ⇒ text؛ وإلا سلّم الشات زي الأول.
-- الصوت مابيتحددش من غير نوع صريح. باقي القواعد زي ما هي بالحرف (SSV بس، الطفل، المشترك، فاصل ٦٠ث، سقف السكان).
-- الجسم منسوخ من الإنتاج (pg_get_functiondef ١٣/١٢). الرجوع: ارجع تعريف 20261231500000.

create or replace function public.zad_ad_reward_grant(p_user uuid default null, p_kind text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  uid uuid;
  today_count int;
  step jsonb;
  next_step jsonb;
  e public.zad_entitlements;
  v_kind text := p_kind;
  min_gap   constant interval := interval '60 seconds';
begin
  if auth.uid() is null and coalesce(auth.role(), '') <> 'service_role' then
    return jsonb_build_object('granted', false, 'reason', 'forbidden');
  end if;
  if auth.uid() is not null and p_user is not null and p_user <> auth.uid() then
    return jsonb_build_object('granted', false, 'reason', 'forbidden');
  end if;

  uid := coalesce(auth.uid(), p_user);
  if uid is null then
    return jsonb_build_object('granted', false, 'reason', 'no user');
  end if;

  if p_kind is not null and p_kind not in ('chat', 'voice', 'scan', 'text') then
    return jsonb_build_object('granted', false, 'reason', 'unknown_kind');
  end if;

  if exists (select 1 from public.family_members where user_id = uid and role = 'child') then
    return jsonb_build_object('granted', false, 'reason', 'kids_no_ads');
  end if;

  -- المشترك مابيتعرضش عليه إعلان من التطبيق: لو جه إعلان باسمه (تطبيق متعدّل) مايتمنحش.
  -- الشريحة المنتهية بتتحسب مجانية (زي zad_entitlement_status).
  if exists (
    select 1 from public.zad_entitlements ent
      join public.zad_tiers t on t.tier = ent.tier
     where ent.user_id = uid and ent.tier <> 'free'
       and (ent.tier_expires_at is null or ent.tier_expires_at > now())
       and not t.ads_enabled
  ) then
    return jsonb_build_object('granted', false, 'reason', 'premium_no_ads');
  end if;

  -- بيقفل صف العميل الأول: callbackين في نفس اللحظة مايعدّوش فاصل الدقيقة سوا.
  perform public.zad_entitlement_refresh(uid);

  if exists (
    select 1 from public.zad_ad_grants
    where user_id = uid and granted_at > now() - min_gap
  ) then
    return jsonb_build_object('granted', false, 'reason', 'too_fast');
  end if;

  -- من غير نوع: الرسايل خلصت ⇒ سلّم الشات؛ وإلا لو النص خلص ⇒ نص؛ وإلا السلّم. الصوت مابيتحددش من هنا أبداً
  -- (٣٥ من ٦٠ حساب صوتهم صفر): الصوت بنوع صريح بس، والسلّم بيدّيه في الخطوة التانية.
  if v_kind is null
     and coalesce((select chat_left from public.zad_entitlements where user_id = uid), 0) > 0
     and coalesce((select used from public.zad_text_ai_usage
                    where user_id = uid and day = (now() at time zone 'utc')::date), 0) >= 40
     and coalesce((select text_bonus from public.zad_entitlements where user_id = uid), 0) = 0 then
    v_kind := 'text';
  end if;

  if v_kind = 'scan' and public.zad_photos_today(uid)
       + coalesce((select scan_left from public.zad_entitlements where user_id = uid), 0) >= 15 then
    return jsonb_build_object('granted', false, 'reason', 'daily_ad_cap');
  end if;

  select count(*) into today_count from public.zad_ad_grants
   where user_id = uid and granted_at >= (now() at time zone 'utc')::date;

  step := case when v_kind is null then public.zad_ad_ladder(today_count + 1)
               else public.zad_ad_kind_reward(v_kind) end;

  insert into public.zad_ad_grants (user_id, kind) values (uid, v_kind);

  update public.zad_entitlements set
    chat_left = chat_left + (step->>'chat')::int,
    ad_attempts_left = ad_attempts_left + (step->>'chat')::int,
    voice_left = voice_left + (step->>'voice')::int,
    ad_voice_left = ad_voice_left + (step->>'voice')::int,
    scan_left = scan_left + (step->>'scan')::int,
    ad_image_left = ad_image_left + (step->>'scan')::int,
    text_bonus = text_bonus + coalesce((step->>'text')::int, 0),
    ad_watch_count = today_count + 1,
    brain_session_expires_at = null,
    updated_at = now()
  where user_id = uid
  returning * into e;

  next_step := case when v_kind is null then public.zad_ad_ladder(today_count + 2) end;

  return jsonb_build_object(
    'granted', true,
    'kind', v_kind,
    'reward', (step->>'chat')::int,
    'reward_voice', (step->>'voice')::int,
    'reward_images', (step->>'scan')::int,
    'chat_left', e.chat_left,
    'voice_left', e.voice_left,
    'images_left', e.scan_left,
    'reward_text', coalesce((step->>'text')::int, 0),
    'text_left', e.text_bonus,
    'ads_today', today_count + 1,
    -- null = مفيش سقف.
    'daily_cap', null,
    'next', next_step,
    -- المفاتيح القديمة عشان تطبيق قديم مايقعش.
    'box_opened', false,
    'box_bonus', 0,
    'box_progress', 0,
    'next_reward', case when next_step is null then null else (next_step->>'chat')::int end
  );
end;
$function$;

revoke all on function public.zad_ad_reward_grant(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_ad_reward_grant(uuid, text) to service_role;
