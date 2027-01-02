-- Undo of 20261234390000_minute_jobs_lighter.sql: drops the index and restores zad_active_user_ids (body from 20261234030000).
drop index if exists public.zad_voice_moments_appt_soon_idx;

create or replace function public.zad_active_user_ids(p_days integer default 7)
returns setof uuid
language sql
stable
security definer
set search_path to 'public'
as $function$
  with since as (select now() - make_interval(days => greatest(1, coalesce(p_days, 7))) as t)
  select distinct u.id
    from zad_users u, since
   where u.id <> 'a11ce000-0000-4000-8000-00000000a11a'
     and not public.zad_account_silent(u.id)
     and (
       u.created_at > since.t
       or exists (select 1 from zad_chat_turns c where c.user_id = u.id and c.role = 'user' and c.created_at > since.t)
       or exists (select 1 from zad_transactions x where x.user_id = u.id and x.created_at > since.t)
       or exists (select 1 from zad_notification_ingest_events e where e.user_id = u.id and e.created_at > since.t)
       or exists (select 1 from agent_actions a where a.user_id = u.id and a.created_at > since.t)
       or exists (select 1 from zad_inventory i where i.user_id = u.id and i.created_at > since.t)
       or exists (select 1 from zad_pharmacy_items p where p.user_id = u.id and p.created_at > since.t)
       or exists (select 1 from telegram_checkin_prompts k where k.user_id = u.id and k.answered_at > since.t)
       or exists (select 1 from zad_fcm_tokens f where f.user_id = u.id and f.updated_at > since.t)
     )
   order by 1;
$function$;
