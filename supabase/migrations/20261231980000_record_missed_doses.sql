-- 1.11 (R12): الجرعة الفايتة تتسجل في السجل.
--
-- مفيش حاجة بتكتب status='missed' في zad_pharmacy_doses، وفيه views بتقراه (zad_view_family وroster: التزام آخر ٧ أيام).
-- zad_record_missed_doses() بتحسب نفس الخانات اللي بتحسبها zad_enqueue_guardian_missed_doses (dose_times بتوقيت سوق
-- صاحب الحساب، has_invalid_dose_time، remaining_quantity، التأجيلات، zad_dose_log، وtaken/skipped قبل الخانة بـ٣ ساعات)
-- لكن بمهلة ٣ ساعات بعد الخانة، ورجوع ٢٤ ساعة، وبتكتب صف واحد 'missed' لكل خانة (scheduled_at = ميعاد الخانة).
-- مفتاح التكرار: الفهرس الفريد zad_doses_unique (user_id, item_id, scheduled_at) + on conflict do nothing.
-- الصف بيتعلّم source = 'system_missed' عشان الرجوع يمسح اللي كتبته الدالة بس.
--
-- لو اتسجّل taken/skipped لنفس الخانة بعد كده: الـtrigger بيمسح صف الفايتة قبل الإدخال، عشان الفهرس الفريد ما يرفضش الجرعة
-- (zad_log_pharmacy_dose_atomic كان هيرجّع duplicate من غير ما يخصم المخزون). السجل يبان taken/skipped مش فايتة.
-- باقي القراء كلهم بيفلتروا status in ('taken','skipped') أو 'taken' فصف الفايتة مش «إجابة» عندهم.

alter table public.zad_pharmacy_doses add column if not exists source text;

create or replace function public.zad_record_missed_doses()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  c_grace constant interval := interval '3 hours';
  c_lookback constant interval := interval '24 hours';
  v_inserted int := 0;
begin
  with slots as (
    select p.user_id as patient_user, p.id as item_id, s.scheduled_at
      from public.zad_pharmacy_items p
      join public.zad_users u on u.id = p.user_id
      cross join lateral (select public.zad_market_timezone(u.country) as tz) z
      cross join lateral unnest(string_to_array(p.dose_times, ',')) as t(raw)
      cross join lateral (values (0), (1)) as d(days_back)
      cross join lateral (
        select (((now() at time zone z.tz)::date - d.days_back) + btrim(t.raw)::time) at time zone z.tz as scheduled_at
      ) s
     where coalesce(p.dose_times, '') <> ''
       and coalesce(p.has_invalid_dose_time, false) = false
       and (p.remaining_quantity is null or p.remaining_quantity > 0)
       and btrim(t.raw) ~ '^([01]?[0-9]|2[0-3]):[0-5][0-9]$'
       and s.scheduled_at <= now() - c_grace
       and s.scheduled_at > now() - c_lookback
       and s.scheduled_at > p.created_at
  ),
  missed as (
    select sl.* from slots sl
     where not exists (
             select 1 from public.zad_pharmacy_doses pd
              where pd.user_id = sl.patient_user and pd.item_id = sl.item_id and pd.status in ('taken', 'skipped')
                and coalesce(pd.taken_at, pd.scheduled_at) >= sl.scheduled_at - interval '3 hours')
       and not exists (
             select 1 from public.zad_dose_log l
              where l.user_id = sl.patient_user and l.pharmacy_item_id = sl.item_id
                and l.taken_at >= sl.scheduled_at - interval '3 hours')
       and not exists (
             select 1 from public.zad_dose_snoozes sn
              where sn.user_id = sl.patient_user and sn.item_id = sl.item_id
                and sn.scheduled_at = sl.scheduled_at and sn.snooze_until > now())
  ),
  ins as (
    insert into public.zad_pharmacy_doses (user_id, item_id, scheduled_at, status, units, source)
    select m.patient_user, m.item_id, m.scheduled_at, 'missed', 0, 'system_missed' from missed m
    on conflict (user_id, item_id, scheduled_at) where scheduled_at is not null do nothing
    returning 1
  )
  select count(*) into v_inserted from ins;
  return v_inserted;
end
$function$;

revoke all on function public.zad_record_missed_doses() from public, anon, authenticated;
grant execute on function public.zad_record_missed_doses() to service_role;

-- جرعة اتجاوب عليها بعد ما اتعلّمت فايتة: صف الفايتة يتشال في نفس الـstatement.
create or replace function public.zad_dose_answer_replaces_missed()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.status in ('taken', 'skipped') and new.scheduled_at is not null then
    delete from public.zad_pharmacy_doses
     where user_id = new.user_id and item_id = new.item_id
       and scheduled_at = new.scheduled_at and status = 'missed';
  end if;
  return new;
end $$;

revoke all on function public.zad_dose_answer_replaces_missed() from public, anon, authenticated;

drop trigger if exists zad_dose_answer_replaces_missed on public.zad_pharmacy_doses;
create trigger zad_dose_answer_replaces_missed
  before insert on public.zad_pharmacy_doses
  for each row execute function public.zad_dose_answer_replaces_missed();

do $cron$
begin
  if to_regnamespace('cron') is null then
    return; -- قاعدة سكراتش للاختبار
  end if;
  perform cron.schedule('record-missed-doses-hourly', '5 * * * *', 'select public.zad_record_missed_doses();');
end
$cron$;

-- الرجوع:
--   select cron.unschedule('record-missed-doses-hourly');
--   drop trigger zad_dose_answer_replaces_missed on public.zad_pharmacy_doses;
--   drop function public.zad_dose_answer_replaces_missed();
--   delete from public.zad_pharmacy_doses where source = 'system_missed';
--   drop function public.zad_record_missed_doses();
--   alter table public.zad_pharmacy_doses drop column source;
