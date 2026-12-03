-- الإعلان بيدّي اللي خلص، ومن غير حد يومي (قرار المالك ٢٠٢٦-١٢-٠٣).
--
-- لما حصة تخلص (رسايل أو صوت أو صورة) التطبيق بيبعت النوع مع الإعلان (SSV custom_data)، وإعلان واحد بيدّي
-- نفس النوع: ٥ رسايل، أو سؤال صوتي، أو صورة. التحليل العميق (brain) بيتدفع من الرسايل (٣)، فإعلان الرسايل بيكفّيه.
--
-- مفيش سقف يومي لإعلانات المكافأة، لا للنوع ولا عام (كان ٩): «لو صوّر ألف صورة، كل واحدة بإعلان».
-- اللي فاضل حمايات مش حدود استعمال: توقيع جوجل (SSV)، ومنحة واحدة لكل transaction_id
-- (zad_ad_ssv_receipts)، و٦٠ ثانية بين منحتين، ومنع الأطفال. المشترك مابيتعرضش عليه إعلان من التطبيق.
--
-- استثناء واحد: التصوير ليه سقف أمان ١٥ صورة في اليوم (meter.ts، قرار المالك ٣/١٢)، فإعلان صورة
-- مابيتمنحش لو المتصوّر النهارده + الرصيد وصلوا للسقف، عشان مفيش إعلان على صورة مش هتتقري.
--
-- من غير نوع (تطبيق قديم، أو زرار «شاهد وخد» العام) = السلّم zad_ad_ladder بالحرف.
--
-- أجسام الدالتين من 20261110210000 (آخر تعريف).

alter table public.zad_ad_grants add column if not exists kind text;

-- الإعلان من نوع بيدّي إيه.
create or replace function public.zad_ad_kind_reward(p_kind text)
returns jsonb
language sql
immutable
set search_path to 'public'
as $$
  select jsonb_build_object(
    'chat',  case when p_kind = 'chat' then 5 else 0 end,
    'voice', case when p_kind = 'voice' then 1 else 0 end,
    'scan',  case when p_kind = 'scan' then 1 else 0 end
  )
$$;

-- الصور اللي اتقبلت النهارده (UTC)، من عدّاد zad_rate_gate اللي meter.ts بيزوّده.
create or replace function public.zad_photos_today(p_user uuid)
returns int
language plpgsql
stable security definer
set search_path to 'public'
as $$
begin
  return coalesce((select day_count from public.zad_rate_gate
    where user_id = p_user and bucket = 'photo_day' and day = (now() at time zone 'utc')::date), 0);
end;
$$;

-- التوقيع اتغيّر: القديم لازم يتشال، وإلا النداء بـp_user بس يبقى ملتبس.
drop function if exists public.zad_ad_reward_grant(uuid);
drop function if exists public.zad_ad_reward_preview();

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

  if p_kind is not null and p_kind not in ('chat', 'voice', 'scan') then
    return jsonb_build_object('granted', false, 'reason', 'unknown_kind');
  end if;

  if exists (select 1 from public.family_members where user_id = uid and role = 'child') then
    return jsonb_build_object('granted', false, 'reason', 'kids_no_ads');
  end if;

  -- بيقفل صف العميل الأول: callbackين في نفس اللحظة مايعدّوش فاصل الدقيقة سوا.
  perform public.zad_entitlement_refresh(uid);

  if exists (
    select 1 from public.zad_ad_grants
    where user_id = uid and granted_at > now() - min_gap
  ) then
    return jsonb_build_object('granted', false, 'reason', 'too_fast');
  end if;

  if p_kind = 'scan' and public.zad_photos_today(uid)
       + coalesce((select scan_left from public.zad_entitlements where user_id = uid), 0) >= 15 then
    return jsonb_build_object('granted', false, 'reason', 'daily_ad_cap');
  end if;

  select count(*) into today_count from public.zad_ad_grants
   where user_id = uid and granted_at >= (now() at time zone 'utc')::date;

  step := case when p_kind is null then public.zad_ad_ladder(today_count + 1)
               else public.zad_ad_kind_reward(p_kind) end;

  insert into public.zad_ad_grants (user_id, kind) values (uid, p_kind);

  update public.zad_entitlements set
    chat_left = chat_left + (step->>'chat')::int,
    ad_attempts_left = ad_attempts_left + (step->>'chat')::int,
    voice_left = voice_left + (step->>'voice')::int,
    ad_voice_left = ad_voice_left + (step->>'voice')::int,
    scan_left = scan_left + (step->>'scan')::int,
    ad_image_left = ad_image_left + (step->>'scan')::int,
    ad_watch_count = today_count + 1,
    brain_session_expires_at = null,
    updated_at = now()
  where user_id = uid
  returning * into e;

  next_step := case when p_kind is null then public.zad_ad_ladder(today_count + 2) end;

  return jsonb_build_object(
    'granted', true,
    'kind', p_kind,
    'reward', (step->>'chat')::int,
    'reward_voice', (step->>'voice')::int,
    'reward_images', (step->>'scan')::int,
    'chat_left', e.chat_left,
    'voice_left', e.voice_left,
    'images_left', e.scan_left,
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

create or replace function public.zad_ad_reward_preview(p_kind text default null)
returns jsonb
language plpgsql
stable security definer
set search_path to 'public'
as $function$
declare
  uid uuid := auth.uid();
  today_count int;
  last_at timestamptz;
  step jsonb;
  min_gap   constant interval := interval '60 seconds';
  wait_s int;
begin
  if uid is null then raise exception 'not signed in' using errcode = '42501'; end if;

  if p_kind is not null and p_kind not in ('chat', 'voice', 'scan') then
    return jsonb_build_object('available', false, 'reason', 'unknown_kind');
  end if;

  if exists (select 1 from public.family_members where user_id = uid and role = 'child') then
    return jsonb_build_object('available', false, 'reason', 'kids_no_ads');
  end if;

  if p_kind = 'scan' and public.zad_photos_today(uid)
       + coalesce((select scan_left from public.zad_entitlements where user_id = uid), 0) >= 15 then
    return jsonb_build_object('available', false, 'reason', 'daily_ad_cap');
  end if;

  select count(*) into today_count from public.zad_ad_grants
   where user_id = uid and granted_at >= (now() at time zone 'utc')::date;
  select max(granted_at) into last_at from public.zad_ad_grants where user_id = uid;

  wait_s := case when last_at is null then 0
                 else greatest(ceil(extract(epoch from (last_at + min_gap - now())))::int, 0) end;
  step := case when p_kind is null then public.zad_ad_ladder(today_count + 1)
               else public.zad_ad_kind_reward(p_kind) end;

  return jsonb_build_object(
    'available', true,
    'reward', (step->>'chat')::int,
    'reward_voice', (step->>'voice')::int,
    'reward_images', (step->>'scan')::int,
    'step', today_count + 1,
    'box_next', false,
    'box_bonus', 0,
    'box_progress', 0,
    'ads_today', today_count,
    'daily_cap', null,
    'wait_seconds', wait_s
  );
end;
$function$;

revoke all on function public.zad_ad_kind_reward(text) from public, anon;
grant execute on function public.zad_ad_kind_reward(text) to authenticated, service_role;
revoke all on function public.zad_photos_today(uuid) from public, anon, authenticated;
grant execute on function public.zad_photos_today(uuid) to service_role;
revoke all on function public.zad_ad_reward_grant(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_ad_reward_grant(uuid, text) to service_role;
revoke all on function public.zad_ad_reward_preview(text) from public, anon;
grant execute on function public.zad_ad_reward_preview(text) to authenticated;
