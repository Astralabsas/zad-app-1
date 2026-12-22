-- L1 signal hygiene: three gaps in what notifications leave behind.
-- 1) raw notification text is kept forever  -> scrub title/body after 30 days (ids, hash and status stay for dedupe).
-- 2) life events never close                -> 'expired' status + daily job, and the home card goes with it.
-- 3) "forget" left reads and notification cards behind -> learned.forget also deletes them.

-- 1) Retention. body is NOT NULL, so scrub to '' exactly like learned.forget does (no schema change).
create or replace function public.zad_scrub_old_notification_text()
returns integer
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_count integer;
begin
  update public.zad_notification_ingest_events
     set title = null, body = ''
   where created_at < now() - interval '30 days'
     and (title is not null or body <> '');
  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;
revoke execute on function public.zad_scrub_old_notification_text() from public, anon, authenticated;

-- 2) Life-event expiry. No existing status means "closed without action", so add one.
alter table public.zad_life_events drop constraint if exists zad_life_events_status_check;
alter table public.zad_life_events add constraint zad_life_events_status_check
  check (status in ('proposed', 'confirmed', 'dismissed', 'expired'));

create or replace function public.zad_expire_stale_life_events()
returns integer
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_count integer;
begin
  with gone as (
    update public.zad_life_events
       set status = 'expired', decided_at = coalesce(decided_at, now())
     where status = 'proposed'
       and ((event_at is not null and event_at < now() - interval '14 days')
         or (event_at is null and created_at < now() - interval '30 days'))
    returning id, user_id
  ), cards as (
    delete from public.zad_insights i
     using gone g
     where i.user_id = g.user_id and i.dedupe_key = 'life_event_' || g.id::text
  )
  select count(*) into v_count from gone;
  return v_count;
end;
$function$;
revoke execute on function public.zad_expire_stale_life_events() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    if exists (select 1 from cron.job where jobname = 'zad-scrub-old-notification-text') then
      perform cron.unschedule('zad-scrub-old-notification-text');
    end if;
    perform cron.schedule('zad-scrub-old-notification-text', '15 3 * * *', $cron$select public.zad_scrub_old_notification_text()$cron$);
    if exists (select 1 from cron.job where jobname = 'zad-expire-stale-life-events') then
      perform cron.unschedule('zad-expire-stale-life-events');
    end if;
    perform cron.schedule('zad-expire-stale-life-events', '45 3 * * *', $cron$select public.zad_expire_stale_life_events()$cron$);
  end if;
end $$;

-- 3) Forget coverage. Same layering as 20261202150000: the current function becomes the inner one, the new wrapper
-- (same settings: no security definer, search_path public) runs it, then clears reads and notification cards.
-- Reads carry no link to an ingest row, and cards are keyed by hash/life-event id, so cleanup is per user.
do $$
begin
  if to_regprocedure('public.zad_intent_learned_pre_hygiene(uuid,text,jsonb,timestamptz)') is null then
    alter function public.zad_intent_learned(uuid, text, jsonb, timestamptz) rename to zad_intent_learned_pre_hygiene;
  end if;
end $$;
revoke all on function public.zad_intent_learned_pre_hygiene(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

create or replace function public.zad_intent_learned(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_res jsonb;
begin
  v_res := public.zad_intent_learned_pre_hygiene(p_uid, p_kind, p_payload, p_occurred);
  if p_kind = 'learned.forget' and coalesce((v_res ->> 'ok')::boolean, false) then
    delete from public.zad_notification_reads where user_id = p_uid;
    delete from public.zad_insights
     where user_id = p_uid and dedupe_key ~ '^(life_event|notif_reminder|notif_ambiguous)_';
  end if;
  return v_res;
end;
$fn$;
revoke all on function public.zad_intent_learned(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;
