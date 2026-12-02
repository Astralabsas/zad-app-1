-- E29-1: «رحت الموعد؟» لصاحب الميعاد وقت الميعاد (قرار المالك ٢٠٢٦-١٢-٠٢)، عشان اللي حضر ونسي «تم» مايتبعتش عنه
-- للطرف التاني. نفس مجموعة التصعيد (20261202210000): طبي، مرة واحدة، 'upcoming'، صاحبه بالغ واتبعتله appointment_soon.
-- من starts_at وجوه الـ١٥ دقيقة بس، ومرة لكل (ميعاد، starts_at). الزرار بيكتب «done» من الباب الموجود؛ هنا مفيش كتابة
-- على الميعاد.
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
    select a.id, a.user_id as owner_id, a.title, a.starts_at,
           public.zad_market_timezone(u.country) as tz,
           'appt_went:' || a.id || ':' || floor(extract(epoch from a.starts_at))::bigint as key
      from public.zad_appointments a
      left join public.zad_users u on u.id = a.user_id
     where a.kind = 'medical' and a.status = 'upcoming' and a.recurrence = 'once'
       and a.starts_at <= now()
       and a.starts_at > now() - c_window
       and public.zad_urgent_is_adult(a.user_id)
       and exists (
         select 1 from public.zad_voice_moments r
          where r.user_id = a.user_id and r.moment = 'appointment_soon'
            and r.facts ->> 'appointment_id' = a.id::text
            and (r.facts ->> 'starts_at')::timestamptz = a.starts_at)
  ),
  ins as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select d.owner_id, 'appointment_went_check',
           jsonb_build_object('appointment_id', d.id, 'title', d.title, 'starts_at', d.starts_at, 'time_zone', d.tz),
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

revoke all on function public.zad_enqueue_appointment_went_check() from public, anon, authenticated;
grant execute on function public.zad_enqueue_appointment_went_check() to service_role;

-- نفس أمر cron (20261202210000) + الدالة الجديدة ولحظتها في قايمة الإيقاظ.
do $cron$
begin
  if to_regnamespace('cron') is null then
    return; -- قاعدة سكراتش للاختبار
  end if;
  perform cron.schedule(
    'reminders-minutely',
    '* * * * *',
    $job$
  select public.zad_enqueue_appointment_moments();
  select public.zad_enqueue_missed_doses();
  select public.zad_enqueue_appointment_went_check();
  select public.zad_enqueue_urgent_unconfirmed();
  select public.zad_enqueue_guardian_missed_doses();
  select net.http_post(
      url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
      ),
      body := '{"action":"process_voice_moments"}'::jsonb,
      timeout_milliseconds := 55000
    ) as request_id
  where exists (
    select 1 from public.zad_voice_moments
    where status = 'pending'
      and moment in ('dose_due', 'dose_nudge', 'dose_missed', 'dose_missed_again', 'appointment_soon', 'family_zone_exit', 'family_zone_back', 'family_dose_missed', 'guardian_dose_missed', 'urgent_dose_unconfirmed', 'urgent_appointment_unconfirmed', 'appointment_went_check')
      and created_at > now() - interval '15 minutes'
  );
  $job$
  );
end
$cron$;
