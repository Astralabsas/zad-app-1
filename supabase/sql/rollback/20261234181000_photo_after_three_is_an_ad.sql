-- Undo of 20261234181000_photo_after_three_is_an_ad.sql: the bodies from 20261234010000_free_messages_a_day.sql and
-- 20261228000000_free_photo_cap.sql. Put the code of meter.ts and the bot back first: without it nothing counts the photos.

create or replace function public.zad_free_quota(p_kind text)
returns int
language sql
immutable
set search_path to 'public'
as $$
  select case p_kind when 'chat' then 30 when 'voice' then 3 when 'scan' then 2 else 0 end
$$;

create or replace function public.zad_entitlement_refresh(p_user uuid)
returns public.zad_entitlements
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  e public.zad_entitlements;
  t public.zad_tiers;
  kept_chat int;
  kept_voice int;
  kept_image int;
begin
  insert into public.zad_entitlements (user_id) values (p_user)
  on conflict (user_id) do nothing;

  select * into e from public.zad_entitlements where user_id = p_user for update;

  -- A lapsed subscription becomes free immediately
  if e.tier <> 'free' and e.tier_expires_at is not null and e.tier_expires_at <= now() then
    e.tier := 'free';
    e.tier_expires_at := null;
    e.cycle_reset_at := now();
    e.media_reset_at := null;
    e.ad_attempts_left := 0;
    e.ad_voice_left := 0;
    e.ad_image_left := 0;
  end if;

  select * into t from public.zad_tiers where tier = e.tier;

  if e.cycle_reset_at <= now() then
    if e.tier = 'free' then
      -- Each kind refills on its own; what ads earned and is still unspent stays on top.
      kept_chat := greatest(least(e.ad_attempts_left, e.chat_left), 0);
      e.chat_left := public.zad_free_quota('chat') + kept_chat;
      e.ad_attempts_left := kept_chat;
      -- Messages come back at the next UTC midnight (2 or 3 in the morning for our markets).
      e.cycle_reset_at := (date_trunc('day', now() at time zone 'utc') + interval '1 day') at time zone 'utc';
    else
      e.brain_left := greatest(t.brain_monthly, 0);
      e.scan_left  := greatest(t.scan_monthly, 0);
      e.chat_left  := greatest(t.chat_monthly, 0);
      e.voice_left := greatest(t.voice_monthly, 0);
      e.ad_attempts_left := 0;
      e.ad_voice_left := 0;
      e.ad_image_left := 0;
      e.cycle_reset_at := now() + interval '1 month';
    end if;
  end if;

  -- Free voice and images keep their own two-hour cycle. A paid row has none, so a plan that ends starts a fresh one.
  if e.tier <> 'free' then
    e.media_reset_at := null;
  elsif e.media_reset_at is null or e.media_reset_at <= now() then
    kept_voice := greatest(least(e.ad_voice_left, e.voice_left), 0);
    kept_image := greatest(least(e.ad_image_left, e.scan_left), 0);
    e.voice_left := public.zad_free_quota('voice') + kept_voice;
    e.scan_left  := public.zad_free_quota('scan') + kept_image;
    e.ad_voice_left := kept_voice;
    e.ad_image_left := kept_image;
    e.media_reset_at := now() + public.zad_free_cycle();
  end if;

  update public.zad_entitlements set
    tier = e.tier,
    tier_expires_at = e.tier_expires_at,
    brain_left = e.brain_left,
    scan_left = e.scan_left,
    chat_left = e.chat_left,
    voice_left = e.voice_left,
    ad_attempts_left = e.ad_attempts_left,
    ad_voice_left = e.ad_voice_left,
    ad_image_left = e.ad_image_left,
    cycle_reset_at = e.cycle_reset_at,
    media_reset_at = e.media_reset_at,
    updated_at = now()
  where user_id = p_user
  returning * into e;

  return e;
end;
$function$;

create or replace function public.zad_entitlement_consume(p_user uuid, p_kind text, p_tz text default 'UTC')
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  e public.zad_entitlements;
  t public.zad_tiers;
  cost int;
  left_now int;
  free_ready boolean;
  v_today date;
begin
  if p_kind not in ('brain', 'scan', 'chat', 'voice') then
    return jsonb_build_object('allowed', false, 'reason', 'unknown_kind');
  end if;

  e := public.zad_entitlement_refresh(p_user);
  select * into t from public.zad_tiers where tier = e.tier;

  -- المجاني: الصوت والصورة كل واحد من رصيده اللي بيتجدد كل ساعتين.
  if e.tier = 'free' and p_kind = 'voice' then
    update public.zad_entitlements set voice_left = voice_left - 1, updated_at = now()
     where user_id = p_user and voice_left > 0 returning voice_left into left_now;
    if left_now is null then
      return jsonb_build_object('allowed', false, 'reason', 'voice_cycle_cap', 'tier', e.tier,
                                'voice_left', 0, 'next_refill_at', e.media_reset_at);
    end if;
    return jsonb_build_object('allowed', true, 'reason', 'quota', 'tier', e.tier,
                              'voice_left', left_now, 'next_refill_at', e.media_reset_at);
  end if;

  -- تصريح الوسائط القديم بالإعلان (لو لسه فيه واحد شغال) بيفضل مجاني.
  if p_kind = 'scan' and e.tier = 'free'
     and e.media_pass_expires_at is not null and e.media_pass_expires_at > now() then
    return jsonb_build_object('allowed', true, 'reason', 'media_pass', 'tier', e.tier,
                              'pass_expires_at', e.media_pass_expires_at);
  end if;

  if e.tier = 'free' and p_kind = 'scan' then
    update public.zad_entitlements set scan_left = scan_left - 1, updated_at = now()
     where user_id = p_user and scan_left > 0 returning scan_left into left_now;
    if left_now is null then
      return jsonb_build_object('allowed', false, 'reason', 'image_cycle_cap', 'tier', e.tier,
                                'images_left', 0, 'next_refill_at', e.media_reset_at);
    end if;
    return jsonb_build_object('allowed', true, 'reason', 'quota', 'tier', e.tier,
                              'images_left', left_now, 'next_refill_at', e.media_reset_at);
  end if;

  -- الباقات المدفوعة: الصوت زي ما كان.
  if p_kind = 'voice' then
    if t.voice_daily >= 0 then
      v_today := (now() at time zone 'utc')::date;
      update public.zad_entitlements set
        voice_day_count = case when voice_day = v_today then voice_day_count + 1 else 1 end,
        voice_day = v_today,
        updated_at = now()
       where user_id = p_user
         and (voice_day is distinct from v_today or voice_day_count < t.voice_daily)
      returning voice_day_count into left_now;
      if left_now is null then
        return jsonb_build_object('allowed', false, 'reason', 'voice_daily_cap', 'tier', e.tier,
                                  'voice_daily', t.voice_daily, 'voice_left', 0,
                                  'voice_resets_at', (v_today + 1)::timestamp at time zone 'utc');
      end if;
      return jsonb_build_object('allowed', true, 'reason', 'quota', 'tier', e.tier,
                                'voice_daily', t.voice_daily, 'voice_left', t.voice_daily - left_now);
    end if;
    if t.voice_monthly < 0 then
      return jsonb_build_object('allowed', true, 'reason', 'unlimited', 'tier', e.tier);
    end if;
    update public.zad_entitlements set voice_left = voice_left - 1, updated_at = now()
     where user_id = p_user and voice_left > 0 returning voice_left into left_now;
    if left_now is null then
      return jsonb_build_object('allowed', false, 'reason', 'quota_exhausted', 'tier', e.tier,
                                'cycle_reset_at', e.cycle_reset_at);
    end if;
    return jsonb_build_object('allowed', true, 'reason', 'quota', 'tier', e.tier, 'left', left_now);
  end if;

  if p_kind = 'brain' and e.tier = 'free'
     and e.brain_session_expires_at is not null and e.brain_session_expires_at > now() then
    return jsonb_build_object('allowed', true, 'reason', 'ad_session', 'tier', e.tier,
                              'session_expires_at', e.brain_session_expires_at);
  end if;

  cost := public.zad_attempt_cost(p_kind);

  update public.zad_entitlements set chat_left = chat_left - cost, updated_at = now()
   where user_id = p_user and chat_left >= cost
  returning chat_left into left_now;
  if left_now is not null then
    return jsonb_build_object('allowed', true, 'reason', 'quota', 'tier', e.tier,
                              'left', left_now, 'cost', cost, 'cycle_reset_at', e.cycle_reset_at);
  end if;

  free_ready := e.tier = 'free' and (e.last_free_brain_at is null
    or e.last_free_brain_at < public.zad_week_start(now(), coalesce(p_tz, 'UTC')));
  if p_kind = 'brain' and free_ready then
    update public.zad_entitlements set last_free_brain_at = now(), updated_at = now()
     where user_id = p_user;
    return jsonb_build_object('allowed', true, 'reason', 'weekly_free', 'tier', e.tier);
  end if;

  return jsonb_build_object(
    'allowed', false,
    'reason', case when e.tier = 'free' then 'needs_ads_or_upgrade' else 'quota_exhausted' end,
    'tier', e.tier,
    'left', e.chat_left,
    'cost', cost,
    'cycle_reset_at', e.cycle_reset_at,
    'ad_watch_count', e.ad_watch_count,
    'next_weekly_free_at', case when e.tier = 'free' and not free_ready
      then public.zad_week_start(now(), coalesce(p_tz, 'UTC')) + interval '7 days' end
  );
end;
$function$;

-- p_peek: بيقول فاضل ولا لأ من غير ما يعدّ.
create or replace function public.zad_free_photo_take(p_user uuid, p_limit int, p_peek boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  e public.zad_entitlements;
  v_day date;
  v_row public.zad_rate_gate;
  v_used int;
begin
  e := public.zad_entitlement_refresh(p_user);
  if e.tier is distinct from 'free' then
    return jsonb_build_object('ok', true, 'counted', false);
  end if;
  v_day := public.zad_free_photo_day(p_user);
  insert into public.zad_rate_gate (user_id, bucket, day, day_count) values (p_user, 'photo_free', v_day, 0)
  on conflict (user_id, bucket) do nothing;
  select * into v_row from public.zad_rate_gate where user_id = p_user and bucket = 'photo_free' for update;
  v_used := case when v_row.day = v_day then v_row.day_count else 0 end;
  if v_used >= greatest(p_limit, 0) then
    return jsonb_build_object('ok', false, 'counted', false, 'used', v_used);
  end if;
  if p_peek then
    return jsonb_build_object('ok', true, 'counted', false, 'used', v_used);
  end if;
  update public.zad_rate_gate set day = v_day, day_count = v_used + 1 where user_id = p_user and bucket = 'photo_free';
  return jsonb_build_object('ok', true, 'counted', true, 'used', v_used + 1);
end $$;
revoke all on function public.zad_free_photo_take(uuid, int, boolean) from public, anon, authenticated;
grant execute on function public.zad_free_photo_take(uuid, int, boolean) to service_role;

drop function if exists public.zad_free_photos_left(uuid);
