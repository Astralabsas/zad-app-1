-- E33 7.5: كود سكوت جديد low_value (مش متأكد إنها تستاهل المقاطعة) يطلع في zad_held_messages بدل other.
-- نسخة 20261107235500 + الكود. Idempotent.
create or replace function public.zad_hold_code(p_text text)
returns text
language sql
immutable
set search_path = public
as $$
  select case
    when p_text is null then 'other'
    when p_text in ('muted', 'quiet_hours', 'reply_hour', 'pacing', 'daily_cap', 'busy_day', 'circumstance', 'low_value') then p_text
    when p_text like 'duplicate:%' then 'duplicate'
    when p_text like 'expired:%' then 'expired'
    when p_text = 'no longer relevant' then 'not_relevant'
    when p_text in ('nothing to tell this week', 'nothing to ask') then 'nothing_new'
    else 'other'
  end;
$$;
