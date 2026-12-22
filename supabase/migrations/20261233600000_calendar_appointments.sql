-- L3: device-calendar events become zad_appointments rows (source 'calendar'), written through
-- zad_commit_intent like every other write. The row id is a deterministic UUID of (user, event ref).
alter table public.zad_appointments drop constraint if exists zad_appointments_source_check;
alter table public.zad_appointments add constraint zad_appointments_source_check
  check (source in ('app', 'voice', 'chat', 'telegram', 'notification', 'calendar'));

-- Copy of 20261122090000 (its only definition) with 'calendar' added to the source list.
create or replace function public.zad_intent_appointment_fields(p_src jsonb, p_full boolean)
returns text
language plpgsql
as $fn$
declare
  v_n numeric;
  v_ts timestamptz;
begin
  if p_full or p_src ? 'title' then
    if jsonb_typeof(p_src -> 'title') <> 'string' or length(btrim(p_src ->> 'title')) not between 2 and 160 then
      return 'appt_title_invalid';
    end if;
  end if;
  if p_full or p_src ? 'starts_at' then
    begin
      v_ts := (p_src ->> 'starts_at')::timestamptz;
    exception when others then
      return 'starts_at_invalid';
    end;
    if v_ts is null then return 'starts_at_invalid'; end if;
  end if;
  if p_full and ((p_src ->> 'kind') is null or (p_src ->> 'kind') not in ('work', 'errand', 'medical', 'family', 'personal', 'other')) then
    return 'kind_invalid';
  end if;
  if p_src ? 'status' and ((p_src ->> 'status') is null or (p_src ->> 'status') not in ('upcoming', 'done', 'cancelled')) then
    return 'status_invalid';
  end if;
  if (p_full or p_src ? 'recurrence') and ((p_src ->> 'recurrence') is null
     or (p_src ->> 'recurrence') not in ('once', 'hourly', 'daily', 'weekly', 'monthly')) then
    return 'appt_recurrence_invalid';
  end if;
  if p_full and ((p_src ->> 'source') is null or (p_src ->> 'source') not in ('app', 'voice', 'chat', 'telegram', 'notification', 'calendar')) then
    return 'source_invalid';
  end if;
  if p_full or p_src ? 'remind_minutes_before' then
    begin
      v_n := (p_src ->> 'remind_minutes_before')::numeric;
    exception when others then
      return 'remind_invalid';
    end;
    if v_n is null or v_n <> trunc(v_n) or v_n < 0 or v_n > 10080 then return 'remind_invalid'; end if;
  end if;
  if p_src ? 'place_label' and length(coalesce(p_src ->> 'place_label', '')) > 120 then
    return 'place_too_long';
  end if;
  if p_src ? 'for_person' and length(btrim(coalesce(p_src ->> 'for_person', ''))) > 40 then
    return 'for_person_invalid';
  end if;
  if p_src ? 'expected_cost' and (p_src ->> 'expected_cost') is not null then
    begin
      v_n := round((p_src ->> 'expected_cost')::numeric, 2);
    exception when others then
      return 'cost_invalid';
    end;
    if v_n <= 0 or v_n > 1000000 then return 'cost_invalid'; end if;
  end if;
  return null;
end;
$fn$;

revoke all on function public.zad_intent_appointment_fields(jsonb, boolean) from public, anon, authenticated, service_role;
