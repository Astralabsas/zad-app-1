-- حصة الأكشنات النصية (توصيات الوصفات، تقرير الشهر، اقتراحات التسوق، تحليل السلوك، العروض...) —
-- طلب المالك ٢٠٢٦-١٢-٠٦: «ملانا إعلانات من غير حيطان». قبل كده كانت من غير رصيد، حد معدّل بس.
--
-- النموذج (نفس موديل الشات: رصيد + إعلان مكافأة + المشترك مفتوح):
--   * المجاني: ٤٠ طلب نصي في اليوم (UTC) — سخي عن قصد، مش حيط.
--   * بعد الحد: رصيد `zad_entitlements.text_bonus` من إعلان المكافأة (النوع 'text'، إعلان = ١٠ طلبات).
--   * المشترك (شريحة مدفوعة سارية، `zad_tiers.ads_enabled = false`): من غير حد.
--   * الرجوع لو الأكشن فشل أو رجع فاضي (`zad_text_ai_refund`).
-- zad_text_ai_take / zad_text_ai_refund لـ service_role بس (zad-core-intelligence/meter.ts).

alter table public.zad_entitlements
  add column if not exists text_bonus int not null default 0 check (text_bonus >= 0);

create table if not exists public.zad_text_ai_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null default (now() at time zone 'utc')::date,
  used int not null default 0 check (used >= 0),
  primary key (user_id, day)
);
alter table public.zad_text_ai_usage enable row level security;
revoke all on public.zad_text_ai_usage from public, anon, authenticated;

create or replace function public.zad_text_ai_take(p_user uuid, p_free int default 40)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  today constant date := (now() at time zone 'utc')::date;
  n int;
  bonus int;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    return jsonb_build_object('allowed', false, 'reason', 'forbidden');
  end if;

  if exists (
    select 1 from public.zad_entitlements ent
      join public.zad_tiers t on t.tier = ent.tier
     where ent.user_id = p_user and ent.tier <> 'free'
       and (ent.tier_expires_at is null or ent.tier_expires_at > now())
       and not t.ads_enabled
  ) then
    return jsonb_build_object('allowed', true, 'reason', 'premium');
  end if;

  delete from public.zad_text_ai_usage where user_id = p_user and day < today - 7;
  insert into public.zad_text_ai_usage (user_id, day, used) values (p_user, today, 0)
    on conflict (user_id, day) do nothing;
  -- قفل الصف: طلبين في نفس اللحظة مايعدّوش الحد مرتين.
  select used into n from public.zad_text_ai_usage where user_id = p_user and day = today for update;

  if n < greatest(p_free, 0) then
    update public.zad_text_ai_usage set used = used + 1 where user_id = p_user and day = today;
    return jsonb_build_object('allowed', true, 'reason', 'free', 'used', n + 1, 'free_per_day', p_free);
  end if;

  update public.zad_entitlements set text_bonus = text_bonus - 1, updated_at = now()
   where user_id = p_user and text_bonus > 0
  returning text_bonus into bonus;
  if found then
    return jsonb_build_object('allowed', true, 'reason', 'bonus', 'text_left', bonus);
  end if;

  return jsonb_build_object('allowed', false, 'reason', 'text_daily_cap', 'used', n, 'free_per_day', p_free);
end;
$function$;

-- p_source = الـreason اللي رجع من zad_text_ai_take ('free' | 'bonus'). غير كده (premium) مفيش حاجة تترجع.
create or replace function public.zad_text_ai_refund(p_user uuid, p_source text)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if coalesce(auth.role(), '') <> 'service_role' then return; end if;
  if p_source = 'free' then
    update public.zad_text_ai_usage set used = greatest(used - 1, 0)
     where user_id = p_user and day = (now() at time zone 'utc')::date;
  elsif p_source = 'bonus' then
    update public.zad_entitlements set text_bonus = text_bonus + 1 where user_id = p_user;
  end if;
end;
$function$;

revoke all on function public.zad_text_ai_take(uuid, int) from public, anon, authenticated;
revoke all on function public.zad_text_ai_refund(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_text_ai_take(uuid, int) to service_role;
grant execute on function public.zad_text_ai_refund(uuid, text) to service_role;

-- مكافأة النوع 'text': ١٠ طلبات نصية (الباقي زي ما كان).
create or replace function public.zad_ad_kind_reward(p_kind text)
returns jsonb
language sql
immutable
set search_path to 'public'
as $$
  select jsonb_build_object(
    'chat',  case when p_kind = 'chat' then 5 else 0 end,
    'voice', case when p_kind = 'voice' then 1 else 0 end,
    'scan',  case when p_kind = 'scan' then 1 else 0 end,
    'text',  case when p_kind = 'text' then 10 else 0 end
  )
$$;

-- إعلان المكافأة بالنوع الجديد (باقي الدالة من 20261231300000 بالحرف).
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
    text_bonus = text_bonus + coalesce((step->>'text')::int, 0),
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

  if p_kind is not null and p_kind not in ('chat', 'voice', 'scan', 'text') then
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
    'reward_text', coalesce((step->>'text')::int, 0),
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

revoke all on function public.zad_ad_reward_preview(text) from public, anon;
grant execute on function public.zad_ad_reward_preview(text) to authenticated;
