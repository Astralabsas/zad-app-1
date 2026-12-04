-- E29-1 (السيرفر): «عاجل» ماتأكدش في ١٥ دقيقة ⇒ إخطار للطرف المربوط التاني مرة واحدة. المسؤولية ماتتنقلش.
-- (قرار المالك ٢٠٢٦-١٢-٠٢.) توسيع لطابور zad_voice_moments وP2.6 (20261128140000)، من غير جدول ولا عمود جديد، ومن غير
-- أي كتابة على الدوا أو الميعاد أو المهام.
--
-- القرارات:
--   * جرعة طفل: دوا ليه مواعيد في صيدلية بالغ، ومتربط بطفل: family_member_id لفرد قاصر في عيلته، أو for_person مطابق
--     بالظبط لاسم فرد بيت kind = 'child' عند صاحب الحساب. اسم مش معروف = مش طفل (مانخمّنش). is_private = ولا إخطار.
--     المسؤول الأول = صاحب الصيدلية (هو اللي بيوصله تذكير الخانة). «ما أكدش» = نفس تعريف P2.6: مفيش taken/skipped/dose_log
--     من ٣ ساعات قبل الخانة، ولا تأجيل شغال.
--   * ميعاد طبي: kind = 'medical' ومرة واحدة، صاحبه بالغ واتبعتله appointment_soon، وبعد ١٥ دقيقة من ميعاده لسه 'upcoming'
--     (التأكيد = «تم» أو الإلغاء من الباب الموجود). المتكرر برا: مفيش تأكيد للمرة الواحدة منه.
--   * الطرف التاني: بالغ واحد في نفس العيلة (spouse/parent الأول، وبعدين الأدمن، وبعدين الأقدم) من اللي مسموح لهم:
--       الدوا: الصيدلية المنزلية مفتوحة للبالغين (20261128190000) إلا لو صاحبها رفض أو لغى مشاركة 'medicines' معاه.
--       الميعاد: موافقة 'tasks' («مهامه ومواعيده») بس.
--   * مرة واحدة للحدث (مفتاح ثابت، ومهما كان المستلم)، ومن غير سقف. شباك ساعتين بعد الميعاد عشان مانبعتش قديم.
--   * مفيش إشارة «طوارئ أمان/بيت» ليها مسؤول وتأكيد، فمفيش حاجة هنا ليها.

-- ── مين ينفع يتقاله ─────────────────────────────────────────────────────────
create or replace function public.zad_urgent_is_adult(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and not public.zad_is_minor_user(p_who)
     and not exists (select 1 from public.family_members where user_id = p_who and member_kind = 'child');
$$;

create or replace function public.zad_urgent_may_tell(p_viewer uuid, p_owner uuid, p_scope text)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_viewer <> p_owner and public.zad_urgent_is_adult(p_viewer)
     and exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                  where a.user_id = p_owner and b.user_id = p_viewer)
     and case p_scope
           when 'medicines' then not exists (
             select 1 from public.zad_family_shares s
              where s.owner_id = p_owner and s.viewer_id = p_viewer and s.scope = 'medicines'
                and s.status in ('declined', 'revoked'))
           when 'tasks' then public.zad_family_share_granted(p_viewer, p_owner, 'tasks')
           else false
         end;
$$;

create or replace function public.zad_urgent_backup(p_primary uuid, p_scope text)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select b.user_id
    from public.family_members a
    join public.family_members b on b.family_id = a.family_id
   where a.user_id = p_primary and b.user_id is not null
     and public.zad_urgent_may_tell(b.user_id, p_primary, p_scope)
   order by (coalesce(b.member_kind, '') in ('spouse', 'parent')) desc, (coalesce(b.role, '') = 'admin') desc, b.created_at, b.id
   limit 1;
$$;

-- الخانة لسه من غير تأكيد (والدوا لسه موجود ومش خاص).
create or replace function public.zad_urgent_dose_open(p_owner uuid, p_item uuid, p_slot timestamptz)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.zad_pharmacy_items p where p.id = p_item and p.user_id = p_owner and not coalesce(p.is_private, false))
     and not exists (
       select 1 from public.zad_pharmacy_doses d
        where d.user_id = p_owner and d.item_id = p_item and d.status in ('taken', 'skipped')
          and coalesce(d.taken_at, d.scheduled_at) >= p_slot - interval '3 hours')
     and not exists (
       select 1 from public.zad_dose_log l
        where l.user_id = p_owner and l.pharmacy_item_id = p_item and l.taken_at >= p_slot - interval '3 hours')
     and not exists (
       select 1 from public.zad_dose_snoozes s
        where s.user_id = p_owner and s.item_id = p_item and s.scheduled_at = p_slot and s.snooze_until > now());
$$;

-- ── التسجيل (كل دقيقة) ──────────────────────────────────────────────────────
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
    select a.id, a.user_id as owner_id, a.title, a.for_person, a.starts_at,
           public.zad_market_timezone(u.country) as tz,
           'urgent_appt:' || a.id || ':' || floor(extract(epoch from a.starts_at))::bigint as key
      from public.zad_appointments a
      left join public.zad_users u on u.id = a.user_id
     where a.kind = 'medical' and a.status = 'upcoming' and a.recurrence = 'once'
       and a.starts_at <= now() - c_wait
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
    select b.backup, 'urgent_appointment_unconfirmed',
           jsonb_build_object(
             'owner_user_id', d.owner_id,
             'primary_name', coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = d.owner_id order by m.created_at, m.id limit 1), 'المسؤول'),
             'subject_name', nullif(btrim(d.for_person), ''),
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

-- ── وقت الإرسال: لسه من غير تأكيد، والمستلم لسه مسموح له ────────────────────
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
      and exists (
        select 1 from public.zad_appointments a
         where a.id = (p_facts ->> 'appointment_id')::uuid and a.user_id = (p_facts ->> 'owner_user_id')::uuid
           and a.status = 'upcoming' and a.starts_at = (p_facts ->> 'starts_at')::timestamptz)
    else false
  end, false);
$$;

revoke all on function public.zad_urgent_is_adult(uuid) from public, anon, authenticated;
revoke all on function public.zad_urgent_may_tell(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.zad_urgent_backup(uuid, text) from public, anon, authenticated;
revoke all on function public.zad_urgent_dose_open(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke all on function public.zad_enqueue_urgent_unconfirmed() from public, anon, authenticated;
revoke all on function public.zad_urgent_still_relevant(uuid, text, jsonb) from public, anon, authenticated;
grant execute on function public.zad_enqueue_urgent_unconfirmed() to service_role;
grant execute on function public.zad_urgent_still_relevant(uuid, text, jsonb) to service_role;

-- ── مايتكررش: دالة المسؤول (P2.6) وتريجر العيلة زي ما هم + استثناء اللي اتبلّغ عاجل ──
create or replace function public.zad_enqueue_guardian_missed_doses()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  c_grace constant interval := interval '45 minutes';   -- المهلة بعد ميعاد الجرعة
  c_lookback constant interval := interval '24 hours';  -- مانرجعش لجرعات قديمة
  c_daily_cap constant int := 5;                        -- أقصى لحظات للمسؤول في اليوم
  v_inserted int := 0;
begin
  with slots as (
    select p.user_id as patient_user, p.id as item_id, p.name as medicine_name, s.scheduled_at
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
  cand as (
    select mi.*, m.display_name as patient_name,
           coalesce(
             case when gm.id is null then null when gm.kind = 'self' then gm.user_id else gm.linked_user_id end,
             m.user_id
           ) as guardian_user
      from missed mi
      join public.zad_household_members m on m.linked_user_id = mi.patient_user and m.archived_at is null
      left join public.zad_household_members gm
        on gm.id = m.guardian_member_id and gm.user_id = m.user_id and gm.archived_at is null
  ),
  ok as (
    select c.*,
           row_number() over (partition by c.guardian_user order by c.scheduled_at, c.item_id) as rn
      from cand c
     where c.guardian_user is not null
       and c.guardian_user <> c.patient_user
       and public.zad_family_share_granted(c.guardian_user, c.patient_user, 'medicines')
       and not exists (
         select 1 from public.zad_voice_moments v
          where v.user_id = c.guardian_user and v.moment = 'family_dose_missed'
            and v.facts ->> 'member_id' = c.patient_user::text
            and coalesce(v.facts -> 'item_ids', '[]'::jsonb) ? c.item_id::text
            and v.created_at >= c.scheduled_at and v.created_at < c.scheduled_at + interval '6 hours')
       -- E29: اتبلّغ خلاص بالإخطار العاجل عن نفس الخانة.
       and not exists (
         select 1 from public.zad_voice_moments u
          where u.user_id = c.guardian_user and u.moment = 'urgent_dose_unconfirmed'
            and u.facts ->> 'patient_user_id' = c.patient_user::text
            and coalesce(u.facts -> 'item_ids', '[]'::jsonb) ? c.item_id::text
            and (u.facts ->> 'scheduled_at')::timestamptz = c.scheduled_at)
  ),
  ins as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select o.guardian_user, 'guardian_dose_missed',
           jsonb_build_object(
             'patient_name', coalesce(nullif(btrim(o.patient_name), ''), 'فرد من العيلة'),
             'patient_user_id', o.patient_user,
             'medicine_name', o.medicine_name,
             'item_id', o.item_id,
             'scheduled_at', o.scheduled_at
           ),
           'guardian_dose_missed:' || o.guardian_user || ':' || o.item_id || ':' || floor(extract(epoch from o.scheduled_at))::bigint
      from ok o
     where o.rn <= greatest(0, c_daily_cap - (
       select count(*) from public.zad_voice_moments v
        where v.user_id = o.guardian_user and v.moment = 'guardian_dose_missed'
          and v.created_at >= now() - interval '24 hours'))
    on conflict (user_id, dedupe_key) do nothing
    returning 1
  )
  select count(*) into v_inserted from ins;
  return v_inserted;
end
$function$;

revoke all on function public.zad_enqueue_guardian_missed_doses() from public, anon, authenticated;
grant execute on function public.zad_enqueue_guardian_missed_doses() to service_role;

create or replace function public.zad_family_dose_missed_fanout()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_anchor timestamptz := coalesce(nullif(new.facts ->> 'scheduled_at', '')::timestamptz, now() - interval '6 hours');
begin
  if new.moment not in ('dose_missed', 'dose_missed_again') then
    return new;
  end if;

  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select s.viewer_id,
         'family_dose_missed',
         jsonb_build_object(
           'member_id', s.owner_id,
           'member_alias', coalesce(nullif(btrim(fo.alias), ''), 'فرد من العيلة'),
           'item_name', new.facts->>'item_name',
           'item_ids', coalesce(new.facts->'item_ids', '[]'::jsonb),
           'scheduled_at', new.facts->>'scheduled_at',
           'time_zone', new.facts->>'time_zone',
           'again', new.moment = 'dose_missed_again',
           'source_moment_id', new.id
         ),
         'family_dose_missed:' || new.id || ':' || s.viewer_id
    from public.zad_family_shares s
    join public.family_members fo on fo.user_id = s.owner_id and fo.family_id = s.family_id
    join public.family_members fv on fv.user_id = s.viewer_id and fv.family_id = s.family_id
   where s.owner_id = new.user_id
     and s.scope = 'medicines'
     and s.status = 'granted'
     and not coalesce((
       select bool_and(exists (
         select 1 from public.zad_voice_moments g
          where g.user_id = s.viewer_id and g.moment = 'guardian_dose_missed'
            and g.facts ->> 'patient_user_id' = s.owner_id::text
            and g.facts ->> 'item_id' = i.item_id
            and g.created_at > now() - interval '6 hours'
            and (g.facts ->> 'scheduled_at')::timestamptz >= v_anchor - interval '1 hour')
        -- E29: أو وصله الإخطار العاجل عن الدوا ده.
        or exists (
         select 1 from public.zad_voice_moments u
          where u.user_id = s.viewer_id and u.moment = 'urgent_dose_unconfirmed'
            and u.facts ->> 'patient_user_id' = s.owner_id::text
            and coalesce(u.facts -> 'item_ids', '[]'::jsonb) ? i.item_id
            and u.created_at > now() - interval '6 hours'
            and (u.facts ->> 'scheduled_at')::timestamptz >= v_anchor - interval '1 hour'))
       from jsonb_array_elements_text(coalesce(new.facts->'item_ids', '[]'::jsonb)) as i(item_id)
     ), false)
  on conflict (user_id, dedupe_key) do nothing;

  return new;
end $$;

revoke all on function public.zad_family_dose_missed_fanout() from public, anon, authenticated;

-- نفس أمر cron (20261128140000) + الدالة الجديدة ولحظتيها في قايمة الإيقاظ.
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
      and moment in ('dose_due', 'dose_nudge', 'dose_missed', 'dose_missed_again', 'appointment_soon', 'family_zone_exit', 'family_zone_back', 'family_dose_missed', 'guardian_dose_missed', 'urgent_dose_unconfirmed', 'urgent_appointment_unconfirmed')
      and created_at > now() - interval '15 minutes'
  );
  $job$
  );
end
$cron$;
