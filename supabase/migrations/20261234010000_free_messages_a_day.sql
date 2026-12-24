-- The free plan gives 30 messages a day (owner, 24 Dec 2026). It was 20 every two hours, up to 240 a day, so one person could
-- use the share of many homes; the median customer sends 3 a day and one day in 73 passed 30. An ad still adds messages.
-- Voice (3) and images (2) keep their two-hour cycle, now on their own clock `media_reset_at`; `cycle_reset_at` is the messages'.
-- Every paid plan gives more than the free one: 100, 200 and 300 messages a day (3000, 6000, 9000 a month).
-- zad_entitlement_refresh and zad_entitlement_consume are the bodies of 20261110210000 with only those lines changed.
-- Undo: run the two function bodies and zad_free_quota of 20261110210000 again, then
--   update public.zad_tiers set chat_monthly = case tier when 'free' then 20 when 'starter' then 300 when 'plus' then 1000 else 2500 end;

alter table public.zad_entitlements add column if not exists media_reset_at timestamptz;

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

-- A running plan gets the difference now, not at its next renewal. Running this file twice adds nothing.
update public.zad_entitlements e
   set chat_left = e.chat_left + n.monthly - t.chat_monthly
  from public.zad_tiers t
  join (values ('starter', 3000), ('plus', 6000), ('pro', 9000)) n(tier, monthly) on n.tier = t.tier
 where e.tier = t.tier and n.monthly > t.chat_monthly;

update public.zad_tiers t
   set chat_monthly = n.monthly
  from (values ('free', 30), ('starter', 3000), ('plus', 6000), ('pro', 9000)) n(tier, monthly)
 where n.tier = t.tier;
