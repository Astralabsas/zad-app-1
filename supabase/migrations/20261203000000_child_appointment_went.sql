-- E29-3: ميعاد طبي لقاصر بحسابه (قرار المالك ٢٠٢٦-١٢-٠٢). المواعيد بس: الصيدلية ممنوعة على القصّر بالـRLS وماتغيّرتش.
--   * المسؤول الأول = البالغ اللي دعاه (family_members.invited_by)، وبعده بالغ واحد تاني. لو invited_by فاضي أو مش بالغ
--     في عيلته: نفس ترتيب zad_urgent_backup (spouse/parent، الأدمن، الأقدم). المسؤولية ماتتنقلش.
--   * وقت الميعاد: «<الاسم> راح الموعد؟» للمسؤول بزرار تأكيد. بعد ١٥ دقيقة من غير «تم» القاصر ولا تأكيد: إخطار واحد
--     للبديل. موافقة 'tasks' بتاعة البالغين مابتتطبقش على القاصر مع ولي أمره، وقاعدة البالغين زي ما هي.
--   * التأكيد من البالغ = appointment.occurrence_confirmed: صف في zad_appointment_confirmations بس.
--   * zad_intent_appointment = نسخة 20261202230000 + فرع المسؤول. zad_urgent_still_relevant = نسخة 20261202230100 + نوعين.
--     أمر cron = نسخة 20261202220000 + الدالة الجديدة.

-- [1] المسؤول، [2] البديل. فاضية لو صاحب الحساب بالغ.
create or replace function public.zad_child_adults(p_child uuid)
returns uuid[] language sql stable security definer set search_path = public, pg_temp as $$
  select array(
    select b.user_id
      from public.family_members a
      join public.family_members b on b.family_id = a.family_id
     where a.user_id = p_child and b.user_id <> p_child
       and not public.zad_urgent_is_adult(p_child)
       and public.zad_urgent_is_adult(b.user_id)
     order by (b.user_id is not distinct from a.invited_by) desc, (coalesce(b.member_kind, '') in ('spouse', 'parent')) desc,
              (coalesce(b.role, '') = 'admin') desc, b.created_at, b.id
     limit 2);
$$;

create or replace function public.zad_child_appointment_open(p_child uuid, p_appt uuid, p_occurrence timestamptz)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select not public.zad_urgent_is_adult(p_child)
     and exists (select 1 from public.zad_appointments a
                  where a.id = p_appt and a.user_id = p_child and a.kind = 'medical' and a.recurrence <> 'hourly')
     and public.zad_appointment_occurrence_open(p_child, p_appt, p_occurrence);
$$;

create or replace function public.zad_enqueue_child_appointments()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  c_wait constant interval := interval '15 minutes';
  c_window constant interval := interval '2 hours';
  v_checks int := 0;
  v_urgent int := 0;
begin
  -- المرة من تذكير appointment_soon بتاع القاصر (زي 20261202230100).
  with due as (
    select distinct a.id, a.user_id as child_id, a.title, o.at as starts_at,
           public.zad_market_timezone(u.country) as tz,
           public.zad_child_adults(a.user_id) as adults,
           coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = a.user_id order by m.created_at, m.id limit 1), 'الصغير') as child_name,
           floor(extract(epoch from o.at))::bigint as epoch
      from public.zad_voice_moments r
      join public.zad_appointments a on a.user_id = r.user_id and a.id::text = r.facts ->> 'appointment_id'
      cross join lateral (select (r.facts ->> 'starts_at')::timestamptz as at) o
      left join public.zad_users u on u.id = a.user_id
     where r.moment = 'appointment_soon' and r.created_at > now() - interval '8 days'
       and o.at <= now() and o.at > now() - c_window
       and public.zad_child_appointment_open(a.user_id, a.id, o.at)
  ),
  checks as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select d.adults[1], 'child_appointment_check',
           jsonb_build_object('child_user_id', d.child_id, 'child_name', d.child_name, 'appointment_id', d.id,
             'title', d.title, 'starts_at', d.starts_at, 'time_zone', d.tz),
           'child_appt_went:' || d.id || ':' || d.epoch
      from due d
     where d.adults[1] is not null and d.starts_at > now() - c_wait
       and not exists (select 1 from public.zad_voice_moments v
                        where v.moment = 'child_appointment_check' and v.dedupe_key = 'child_appt_went:' || d.id || ':' || d.epoch)
    on conflict (user_id, dedupe_key) do nothing
    returning 1
  ),
  urgent as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select d.adults[2], 'urgent_child_appointment_unconfirmed',
           jsonb_build_object('child_user_id', d.child_id, 'child_name', d.child_name,
             'primary_name', coalesce((select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = d.adults[1] order by m.created_at, m.id limit 1), 'المسؤول'),
             'appointment_id', d.id, 'title', d.title, 'starts_at', d.starts_at, 'time_zone', d.tz),
           'urgent_child_appt:' || d.id || ':' || d.epoch
      from due d
     where d.adults[2] is not null and d.starts_at <= now() - c_wait
       and not exists (select 1 from public.zad_voice_moments v
                        where v.moment = 'urgent_child_appointment_unconfirmed' and v.dedupe_key = 'urgent_child_appt:' || d.id || ':' || d.epoch)
    on conflict (user_id, dedupe_key) do nothing
    returning 1
  )
  select (select count(*) from checks), (select count(*) from urgent) into v_checks, v_urgent;
  return v_checks + v_urgent;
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
    when 'child_appointment_check' then
      p_viewer = (public.zad_child_adults((p_facts ->> 'child_user_id')::uuid))[1]
      and (p_facts ->> 'starts_at')::timestamptz > now() - interval '15 minutes'
      and public.zad_child_appointment_open(
        (p_facts ->> 'child_user_id')::uuid, (p_facts ->> 'appointment_id')::uuid, (p_facts ->> 'starts_at')::timestamptz)
    when 'urgent_child_appointment_unconfirmed' then
      p_viewer = (public.zad_child_adults((p_facts ->> 'child_user_id')::uuid))[2]
      and public.zad_child_appointment_open(
        (p_facts ->> 'child_user_id')::uuid, (p_facts ->> 'appointment_id')::uuid, (p_facts ->> 'starts_at')::timestamptz)
    else false
  end, false);
$$;

revoke all on function public.zad_child_adults(uuid) from public, anon, authenticated;
revoke all on function public.zad_child_appointment_open(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke all on function public.zad_enqueue_child_appointments() from public, anon, authenticated;
grant execute on function public.zad_enqueue_child_appointments() to service_role;

create or replace function public.zad_intent_appointment(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_src jsonb;
  v_row public.zad_appointments%rowtype;
  v_row_id uuid;
  v_new_id uuid;
  v_before jsonb := '{}'::jsonb;
  v_key text;
  v_reason text;
  v_member uuid;
  v_occ timestamptz;
  v_ref timestamptz;
  v_guardian boolean := false;
begin
  if p_kind not in ('appointment.added', 'appointment.updated', 'appointment.deleted', 'appointment.occurrence_confirmed') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('appointment.updated', 'appointment.deleted', 'appointment.occurrence_confirmed') then
    begin
      select * into v_row from public.zad_appointments
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    -- E29-3: مسؤول القاصر أو بديله يأكد مرة من ميعاده الطبي بس (صف تأكيد، من غير أي كتابة على الميعاد).
    if v_row.id is null and p_kind = 'appointment.occurrence_confirmed' then
      begin
        select a.* into v_row from public.zad_appointments a
         where a.id = (v_payload ->> 'item_id')::uuid and a.kind = 'medical' and a.recurrence <> 'hourly'
           and p_uid = any (public.zad_child_adults(a.user_id)) for update;
      exception when others then
        v_row := null;
      end;
      v_guardian := v_row.id is not null;
    end if;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'appointment.occurrence_confirmed' then
    -- «رحت المرة دي»: صف تأكيد بس. صف الميعاد مابيتلمسش، فالسلسلة عمرها ما تتقفل من هنا.
    if v_row.recurrence = 'once' and not v_guardian then
      return jsonb_build_object('ok', false, 'reason', 'not_recurring');
    end if;
    -- المسؤول: مرة محددة ووقتها جه؛ والمرة الواحدة اللي اتقفلت «done» لسه ينفع تتأكد.
    if v_guardian and nullif(v_payload ->> 'occurrence_at', '') is null then
      return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
    end if;
    if v_row.status <> 'upcoming' and not (v_guardian and v_row.status = 'done') then
      return jsonb_build_object('ok', false, 'reason', 'appt_not_upcoming');
    end if;
    if nullif(v_payload ->> 'occurrence_at', '') is not null then
      begin
        v_occ := (v_payload ->> 'occurrence_at')::timestamptz;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
      end;
      -- المرة لازم تكون الحالية، أو واحدة اتبعتلها تذكير (الصف ممكن يكون اتنقل للي بعدها).
      if v_occ <> v_row.starts_at and not exists (
        select 1 from public.zad_voice_moments r
         where r.user_id = v_row.user_id and r.moment = 'appointment_soon' and r.facts ->> 'appointment_id' = v_row.id::text
           and (r.facts ->> 'starts_at')::timestamptz = v_occ) then
        return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
      end if;
    else
      -- زرار «تم» في التطبيق: آخر مرة اتبعتلها تذكير وعدّى ميعادها من ١٢ ساعة بالكتير، وإلا المرة المعروضة في الصف.
      v_ref := least(coalesce(p_occurred, now()), now());
      select max((r.facts ->> 'starts_at')::timestamptz) into v_occ from public.zad_voice_moments r
       where r.user_id = p_uid and r.moment = 'appointment_soon' and r.facts ->> 'appointment_id' = v_row.id::text
         and (r.facts ->> 'starts_at')::timestamptz <= v_ref
         and (r.facts ->> 'starts_at')::timestamptz > v_ref - interval '12 hours';
      v_occ := coalesce(v_occ, v_row.starts_at);
    end if;
    if v_guardian and v_occ > now() then
      return jsonb_build_object('ok', false, 'reason', 'occurrence_unknown');
    end if;
    insert into public.zad_appointment_confirmations (appointment_id, occurrence_at, user_id)
    values (v_row.id, v_occ, p_uid)
    on conflict (appointment_id, occurrence_at) do nothing;
    return jsonb_build_object('ok', true, 'row_id', v_row.id,
      'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'occurrence_at', v_occ));
  end if;

  -- الفرد المربوط بالميعاد لازم يكون من عيلة صاحبه.
  v_src := case p_kind when 'appointment.added' then v_payload when 'appointment.updated' then v_payload -> 'patch' end;
  if nullif(v_src ->> 'family_member_id', '') is not null then
    begin
      v_member := (v_src ->> 'family_member_id')::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'member_not_in_family');
    end;
    if not public.zad_appointment_member_ok(p_uid, v_member) then
      return jsonb_build_object('ok', false, 'reason', 'member_not_in_family');
    end if;
  end if;

  if p_kind = 'appointment.added' then
    -- العميل (الـOutbox) بيختار id الصف. لو الصف ده بتاعي موجود فالنية اتطبقت قبل كده بمفتاح تاني: رجّعه من غير كتابة.
    -- لو بتاع حد تاني أو id مش UUID: item_not_found (من غير ما نقول إنه موجود).
    if nullif(v_payload ->> 'item_id', '') is not null then
      begin
        v_new_id := (v_payload ->> 'item_id')::uuid;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'item_not_found');
      end;
      select * into v_row from public.zad_appointments where id = v_new_id;
      if v_row.id is not null then
        if v_row.user_id <> p_uid then
          return jsonb_build_object('ok', false, 'reason', 'item_not_found');
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row.id,
          'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'after', to_jsonb(v_row), 'replayed', true));
      end if;
    end if;
    v_src := jsonb_build_object('kind', 'personal', 'remind_minutes_before', 0, 'recurrence', 'once', 'source', 'chat') || v_payload;
    v_reason := public.zad_intent_appointment_fields(v_src, true);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    insert into public.zad_appointments (id, user_id, title, kind, starts_at, place_label, remind_minutes_before, recurrence, source,
                                         for_person, expected_cost, family_member_id)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, btrim(v_src ->> 'title'), v_src ->> 'kind', (v_src ->> 'starts_at')::timestamptz,
            nullif(v_src ->> 'place_label', ''), (v_src ->> 'remind_minutes_before')::numeric::int, v_src ->> 'recurrence',
            v_src ->> 'source', nullif(btrim(coalesce(v_src ->> 'for_person', '')), ''),
            round((v_src ->> 'expected_cost')::numeric, 2), v_member)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(a) from public.zad_appointments a where a.id = v_row_id));
  elsif p_kind = 'appointment.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('status', 'starts_at', 'title', 'place_label', 'recurrence', 'remind_minutes_before', 'expected_cost', 'family_member_id') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
      v_before := v_before || jsonb_build_object(v_key, to_jsonb(v_row) -> v_key);
    end loop;
    v_reason := public.zad_intent_appointment_fields(v_patch, false);
    if v_reason is not null then
      return jsonb_build_object('ok', false, 'reason', v_reason);
    end if;
    update public.zad_appointments
       set status = case when v_patch ? 'status' then v_patch ->> 'status' else status end,
           starts_at = case when v_patch ? 'starts_at' then (v_patch ->> 'starts_at')::timestamptz else starts_at end,
           title = case when v_patch ? 'title' then btrim(v_patch ->> 'title') else title end,
           place_label = case when v_patch ? 'place_label' then nullif(v_patch ->> 'place_label', '') else place_label end,
           recurrence = case when v_patch ? 'recurrence' then v_patch ->> 'recurrence' else recurrence end,
           remind_minutes_before = case when v_patch ? 'remind_minutes_before'
                                        then (v_patch ->> 'remind_minutes_before')::numeric::int else remind_minutes_before end,
           expected_cost = case when v_patch ? 'expected_cost' then round((v_patch ->> 'expected_cost')::numeric, 2) else expected_cost end,
           family_member_id = case when v_patch ? 'family_member_id' then v_member else family_member_id end,
           updated_at = now()
     where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', (select to_jsonb(a) from public.zad_appointments a where a.id = v_row_id));
  else
    delete from public.zad_appointments where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;
revoke all on function public.zad_intent_appointment(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- نفس أمر cron (20261202220000) + دالة القاصر ولحظتيها في قايمة الإيقاظ.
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
  select public.zad_enqueue_child_appointments();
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
      and moment in ('dose_due', 'dose_nudge', 'dose_missed', 'dose_missed_again', 'appointment_soon', 'family_zone_exit', 'family_zone_back', 'family_dose_missed', 'guardian_dose_missed', 'urgent_dose_unconfirmed', 'urgent_appointment_unconfirmed', 'appointment_went_check', 'child_appointment_check', 'urgent_child_appointment_unconfirmed')
      and created_at > now() - interval '15 minutes'
  );
  $job$
  );
end
$cron$;
