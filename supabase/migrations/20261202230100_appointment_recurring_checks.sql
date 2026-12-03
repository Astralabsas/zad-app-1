-- E29-2 (ب): «رحت الموعد؟» والتصعيد بقوا شاملين الميعاد الطبي المتكرر، لكل مرة لوحدها. المرة المتأكدة مابتبعتش حاجة.
-- الدالتين = 20261202210000 / 20261202220000 + مصدر المرة بقى تذكير appointment_soon (صف المتكرر بيتنقل بعد ١٠ دقايق)،
-- ومفتاح التكرار زي ما هو (ميعاد، وقت المرة). أمر الكرون ماتغيّرش.

-- المرة دي لسه مستنية تأكيد؟ المرة الواحدة: الصف بنفس الوقت. المتكرر: الصف على المرة دي أو اتنقل لمرة بعدها من نفس
-- السلسلة (لو اتعدّل لوقت تاني يبقى مش هي)، ومفيش صف تأكيد ليها.
create or replace function public.zad_appointment_occurrence_open(p_owner uuid, p_appt uuid, p_occurrence timestamptz)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.zad_appointments a
      left join public.zad_users u on u.id = a.user_id
     where a.id = p_appt and a.user_id = p_owner and a.status = 'upcoming'
       and (a.starts_at = p_occurrence
            or (a.recurrence <> 'once' and a.starts_at > p_occurrence
                and a.starts_at = public.zad_next_appointment_start(
                      p_occurrence, a.recurrence, public.zad_market_timezone(u.country), a.starts_at - interval '1 second'))))
     and not exists (select 1 from public.zad_appointment_confirmations c
                      where c.appointment_id = p_appt and c.occurrence_at = p_occurrence);
$$;
revoke all on function public.zad_appointment_occurrence_open(uuid, uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.zad_appointment_occurrence_open(uuid, uuid, timestamptz) to service_role;

create or replace function public.zad_enqueue_urgent_unconfirmed()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  c_wait constant interval := interval '15 minutes';
  c_window constant interval := interval '2 hours';
  v_doses int := 0;
  v_appts int := 0;
begin
  with slots as (
    select p.user_id as owner_id, p.id as item_id, p.name as medicine_name, p.family_member_id, p.for_person,
           s.scheduled_at, z.tz
      from public.zad_pharmacy_items p
      left join public.zad_users u on u.id = p.user_id
      cross join lateral (select public.zad_market_timezone(u.country) as tz) z
      cross join lateral unnest(string_to_array(p.dose_times, ',')) as t(raw)
      cross join lateral (values (0), (1)) as d(days_back)
      cross join lateral (
        select (((now() at time zone z.tz)::date - d.days_back) + btrim(t.raw)::time) at time zone z.tz as scheduled_at
      ) s
     where coalesce(p.dose_times, '') <> ''
       and not coalesce(p.is_private, false)
       and coalesce(p.has_invalid_dose_time, false) = false
       and (p.remaining_quantity is null or p.remaining_quantity > 0)
       and btrim(t.raw) ~ '^([01]?[0-9]|2[0-3]):[0-5][0-9]$'
       and s.scheduled_at <= now() - c_wait
       and s.scheduled_at > now() - c_window
       and s.scheduled_at > p.created_at
  ),
  child as (
    select sl.*, coalesce(f.id, h.id) as subject_id, coalesce(nullif(btrim(f.alias), ''), h.display_name) as subject_name
      from slots sl
      left join lateral (
        select m.id, m.alias from public.family_members m
         where m.id = sl.family_member_id
           and m.family_id in (select o.family_id from public.family_members o where o.user_id = sl.owner_id)
           and (m.role = 'child' or m.member_kind = 'child' or public.zad_is_minor_user(m.user_id))
      ) f on true
      left join lateral (
        select hm.id, hm.display_name from public.zad_household_members hm
         where sl.family_member_id is null and hm.user_id = sl.owner_id and hm.kind = 'child' and hm.archived_at is null
           and lower(btrim(hm.display_name)) = lower(btrim(sl.for_person))
         order by hm.id limit 1
      ) h on true
     where coalesce(f.id, h.id) is not null
  ),
  grouped as (
    select c.owner_id, c.subject_id, c.scheduled_at, c.tz,
           min(c.subject_name) as subject_name,
           string_agg(c.medicine_name, '، ' order by c.medicine_name, c.item_id) as medicine_name,
           jsonb_agg(c.item_id order by c.medicine_name, c.item_id) as item_ids,
           'urgent_dose:' || c.owner_id || ':' || c.subject_id || ':' || floor(extract(epoch from c.scheduled_at))::bigint as key
      from child c
     where public.zad_urgent_is_adult(c.owner_id)
       and public.zad_urgent_dose_open(c.owner_id, c.item_id, c.scheduled_at)
     group by c.owner_id, c.subject_id, c.scheduled_at, c.tz
  ),
  ins as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select b.backup, 'urgent_dose_unconfirmed',
           jsonb_build_object(
             'patient_user_id', g.owner_id,
             'primary_name', coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = g.owner_id order by m.created_at, m.id limit 1), 'المسؤول'),
             'subject_name', coalesce(g.subject_name, 'الطفل'),
             'medicine_name', g.medicine_name,
             'item_ids', g.item_ids,
             'scheduled_at', g.scheduled_at,
             'time_zone', g.tz),
           g.key
      from grouped g
      cross join lateral (select public.zad_urgent_backup(g.owner_id, 'medicines') as backup) b
     where b.backup is not null
       and not exists (select 1 from public.zad_voice_moments v where v.moment = 'urgent_dose_unconfirmed' and v.dedupe_key = g.key)
    on conflict (user_id, dedupe_key) do nothing
    returning 1
  )
  select count(*) into v_doses from ins;

  with due as (
    -- المرة بتتاخد من تذكيرها مش من صف الميعاد: المتكرر بيتنقل للي بعده بعد ١٠ دقايق.
    select distinct a.id, a.user_id as owner_id, a.title, o.at as starts_at,
           coalesce((select nullif(btrim(m.alias), '') from public.family_members m
                      where m.id = a.family_member_id and public.zad_appointment_member_ok(a.user_id, m.id)),
                    nullif(btrim(a.for_person), '')) as person,
           public.zad_market_timezone(u.country) as tz,
           'urgent_appt:' || a.id || ':' || floor(extract(epoch from o.at))::bigint as key
      from public.zad_voice_moments r
      join public.zad_appointments a on a.user_id = r.user_id and a.id::text = r.facts ->> 'appointment_id'
      cross join lateral (select (r.facts ->> 'starts_at')::timestamptz as at) o
      left join public.zad_users u on u.id = a.user_id
     where r.moment = 'appointment_soon' and r.created_at > now() - interval '8 days'
       and a.kind = 'medical' and a.recurrence <> 'hourly'
       and o.at <= now() - c_wait
       and o.at > now() - c_window
       and public.zad_urgent_is_adult(a.user_id)
       and public.zad_appointment_occurrence_open(a.user_id, a.id, o.at)
  ),
  ins as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select b.backup, 'urgent_appointment_unconfirmed',
           jsonb_build_object(
             'owner_user_id', d.owner_id,
             'primary_name', coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = d.owner_id order by m.created_at, m.id limit 1), 'المسؤول'),
             'subject_name', d.person,
             'appointment_id', d.id,
             'title', d.title,
             'starts_at', d.starts_at,
             'time_zone', d.tz),
           d.key
      from due d
      cross join lateral (select public.zad_urgent_backup(d.owner_id, 'tasks') as backup) b
     where b.backup is not null
       and not exists (select 1 from public.zad_voice_moments v where v.moment = 'urgent_appointment_unconfirmed' and v.dedupe_key = d.key)
    on conflict (user_id, dedupe_key) do nothing
    returning 1
  )
  select count(*) into v_appts from ins;

  return v_doses + v_appts;
end
$function$;

create or replace function public.zad_enqueue_appointment_went_check()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  c_window constant interval := interval '15 minutes';
  v_inserted int := 0;
begin
  with due as (
    select distinct a.id, a.user_id as owner_id, a.title, o.at as starts_at, a.recurrence,
           public.zad_market_timezone(u.country) as tz,
           'appt_went:' || a.id || ':' || floor(extract(epoch from o.at))::bigint as key
      from public.zad_voice_moments r
      join public.zad_appointments a on a.user_id = r.user_id and a.id::text = r.facts ->> 'appointment_id'
      cross join lateral (select (r.facts ->> 'starts_at')::timestamptz as at) o
      left join public.zad_users u on u.id = a.user_id
     where r.moment = 'appointment_soon' and r.created_at > now() - interval '8 days'
       and a.kind = 'medical' and a.recurrence <> 'hourly'
       and o.at <= now()
       and o.at > now() - c_window
       and public.zad_urgent_is_adult(a.user_id)
       and public.zad_appointment_occurrence_open(a.user_id, a.id, o.at)
  ),
  ins as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select d.owner_id, 'appointment_went_check',
           jsonb_build_object('appointment_id', d.id, 'title', d.title, 'starts_at', d.starts_at, 'time_zone', d.tz, 'recurrence', d.recurrence),
           d.key
      from due d
     where not exists (select 1 from public.zad_voice_moments v where v.moment = 'appointment_went_check' and v.dedupe_key = d.key)
    on conflict (user_id, dedupe_key) do nothing
    returning 1
  )
  select count(*) into v_inserted from ins;
  return v_inserted;
end
$function$;

create or replace function public.zad_urgent_still_relevant(p_viewer uuid, p_moment text, p_facts jsonb)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(case p_moment
    when 'urgent_dose_unconfirmed' then
      public.zad_urgent_may_tell(p_viewer, (p_facts ->> 'patient_user_id')::uuid, 'medicines')
      and exists (
        select 1 from jsonb_array_elements_text(p_facts -> 'item_ids') as i(item_id)
         where public.zad_urgent_dose_open((p_facts ->> 'patient_user_id')::uuid, i.item_id::uuid, (p_facts ->> 'scheduled_at')::timestamptz))
    when 'urgent_appointment_unconfirmed' then
      public.zad_urgent_may_tell(p_viewer, (p_facts ->> 'owner_user_id')::uuid, 'tasks')
      and public.zad_appointment_occurrence_open(
        (p_facts ->> 'owner_user_id')::uuid, (p_facts ->> 'appointment_id')::uuid, (p_facts ->> 'starts_at')::timestamptz)
    else false
  end, false);
$$;
