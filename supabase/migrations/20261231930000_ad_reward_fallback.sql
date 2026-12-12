-- 5-second SSV fallback with atomic duplicate prevention (owner 2026-12-09).
--
-- Keeps `zad_ad_reward_grant` restricted to `service_role` so existing security
-- invariants remain intact. When AdMob SSV is delayed beyond 5 seconds after
-- `onUserEarnedReward`, `zad-brain` (authenticated via JWT) calls this RPC:
--   1. Acquires an advisory lock per user so SSV and fallback cannot race.
--   2. If today's grant count already exceeds `p_expected_ads_today`, SSV already
--      landed — returns `already_granted: true` with no duplicate grant.
--   3. Otherwise delegates to `zad_ad_reward_grant`, which enforces the 60-second
--      `min_gap`, kids/premium exclusions, and updates `zad_entitlements`.

create or replace function public.zad_ad_reward_fallback_service(
  p_user uuid,
  p_kind text default null,
  p_expected_ads_today int default null
) returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_today_count int;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    return jsonb_build_object('granted', false, 'reason', 'forbidden');
  end if;
  if p_user is null then
    return jsonb_build_object('granted', false, 'reason', 'no user');
  end if;

  perform pg_advisory_xact_lock(hashtext('zad_ad_reward:' || p_user::text));

  select count(*) into v_today_count
    from public.zad_ad_grants
   where user_id = p_user
     and granted_at >= (now() at time zone 'utc')::date;

  if p_expected_ads_today is not null and v_today_count > p_expected_ads_today then
    return jsonb_build_object(
      'granted', false,
      'already_granted', true,
      'reason', 'already_granted',
      'ads_today', v_today_count
    );
  end if;

  return public.zad_ad_reward_grant(p_user, p_kind);
end;
$function$;

revoke all on function public.zad_ad_reward_fallback_service(uuid, text, int) from public, anon, authenticated;
grant execute on function public.zad_ad_reward_fallback_service(uuid, text, int) to service_role;
