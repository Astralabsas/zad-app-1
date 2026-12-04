-- Item 48 (Ramadan), last part: Zad's non-urgent alerts wait for iftar. The phone sends the daily window (Fajr rounded
-- down and Maghrib rounded up to 15 minutes, account clock) and the last day it applies, at most 7 days ahead; never a
-- position. No window = nothing held. Medicine alerts and the customer's own reminders never wait (agentTasksRunner).

alter table public.zad_users
  add column if not exists alert_hold_from time,
  add column if not exists alert_hold_to time,
  add column if not exists alert_hold_until date;

create or replace function public.zad_set_alert_hold(p_from time, p_to time, p_until date)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $fn$
declare
  v_uid uuid := auth.uid();
  v_clear boolean := p_from is null or p_to is null or p_until is null;
begin
  if v_uid is null then
    return false;
  end if;
  if not v_clear and (p_from >= p_to or p_to - p_from > interval '20 hours' or p_until > current_date + 8) then
    return false;
  end if;
  update public.zad_users set
    alert_hold_from = case when v_clear then null else p_from end,
    alert_hold_to = case when v_clear then null else p_to end,
    alert_hold_until = case when v_clear then null else p_until end
  where id = v_uid;
  return found;
end $fn$;
revoke all on function public.zad_set_alert_hold(time, time, date) from public, anon, authenticated, service_role;
grant execute on function public.zad_set_alert_hold(time, time, date) to authenticated;

-- 'fasting' shows in «اللي سكتّ عنه» instead of falling to 'other'. 20261209000000 plus the code.
create or replace function public.zad_hold_code(p_text text)
returns text
language sql
immutable
set search_path = public
as $$
  select case
    when p_text is null then 'other'
    when p_text in ('muted', 'quiet_hours', 'reply_hour', 'pacing', 'daily_cap', 'busy_day', 'circumstance', 'low_value', 'fasting') then p_text
    when p_text like 'duplicate:%' then 'duplicate'
    when p_text like 'expired:%' then 'expired'
    when p_text = 'no longer relevant' then 'not_relevant'
    when p_text in ('nothing to tell this week', 'nothing to ask') then 'nothing_new'
    else 'other'
  end;
$$;
