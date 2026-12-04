-- E29-2 (أ): تأكيد لكل مرة من الميعاد المتكرر، وربط الميعاد بفرد العيلة.
--   * zad_appointment_confirmations: صف لكل (ميعاد، وقت المرة). صاحبه بيقرا بتاعه بس، والكتابة من الباب بس.
--   * appointment.occurrence_confirmed {item_id، occurrence_at اختياري}: للمتكرر بس، من غير أي كتابة على الميعاد.
--   * zad_appointments.family_member_id زي zad_pharmacy_items.family_member_id (20260723000000)، ولازم من عيلة صاحب الميعاد.
--     الباك-فيل بالاسم المطابق بالظبط لفرد واحد بس؛ مفيش تخمين.
--   * zad_intent_appointment = نسخة 20261129040000 + النوع ده و family_member_id.
--   * zad_commit_my_intent = نسخة 20261202170000 + 'appointment.occurrence_confirmed'.

alter table public.zad_appointments
  add column if not exists family_member_id uuid references public.family_members(id) on delete set null;
create index if not exists idx_zad_appointments_family_member_id on public.zad_appointments (family_member_id);

create table if not exists public.zad_appointment_confirmations (
  appointment_id uuid not null references public.zad_appointments(id) on delete cascade,
  occurrence_at timestamptz not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  confirmed_at timestamptz not null default now(),
  primary key (appointment_id, occurrence_at)
);
create index if not exists idx_zad_appointment_confirmations_user on public.zad_appointment_confirmations (user_id);
alter table public.zad_appointment_confirmations enable row level security;
drop policy if exists zad_appointment_confirmations_own on public.zad_appointment_confirmations;
create policy zad_appointment_confirmations_own on public.zad_appointment_confirmations
  for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.zad_appointment_confirmations from public, anon, authenticated;
grant select on public.zad_appointment_confirmations to authenticated, service_role;

create or replace function public.zad_appointment_member_ok(p_owner uuid, p_member uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.family_members m
     where m.id = p_member
       and m.family_id in (select o.family_id from public.family_members o where o.user_id = p_owner));
$$;
revoke all on function public.zad_appointment_member_ok(uuid, uuid) from public, anon, authenticated;

update public.zad_appointments a
   set family_member_id = s.member_id
  from (
    select x.id as appointment_id, (array_agg(m.id))[1] as member_id
      from public.zad_appointments x
      join public.family_members o on o.user_id = x.user_id
      join public.family_members m on m.family_id = o.family_id and btrim(m.alias) = btrim(x.for_person)
     where x.family_member_id is null and nullif(btrim(x.for_person), '') is not null
     group by x.id
    having count(distinct m.id) = 1
  ) s
 where a.id = s.appointment_id;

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
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'appointment.occurrence_confirmed' then
    -- «رحت المرة دي»: صف تأكيد بس. صف الميعاد مابيتلمسش، فالسلسلة عمرها ما تتقفل من هنا.
    if v_row.recurrence = 'once' then
      return jsonb_build_object('ok', false, 'reason', 'not_recurring');
    end if;
    if v_row.status <> 'upcoming' then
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
         where r.user_id = p_uid and r.moment = 'appointment_soon' and r.facts ->> 'appointment_id' = v_row.id::text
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

create or replace function public.zad_commit_my_intent(
  p_kind text,
  p_client_event_id text,
  p_payload jsonb,
  p_occurred_at timestamptz default null,
  p_trace_id text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $w$
declare
  v_uid uuid := auth.uid();
  v_intent jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  if p_kind is null or p_kind not in ('inventory.added', 'inventory.consumed', 'inventory.quantity_set',
                                      'inventory.rate_corrected',
                                      'money.logged', 'money.updated', 'money.deleted', 'money.limit_set',
                                      'money.category_budget_set', 'money.reclassified_cash_withdrawal',
                                      'settings.emergency_fund_set',
                                      'debt.added', 'debt.updated', 'debt.deleted',
                                      'obligation.added', 'obligation.updated', 'obligation.deleted',
                                      'subscription.added', 'subscription.updated', 'subscription.deleted',
                                      'settings.cycle_start_set', 'settings.market_set', 'settings.app_flag_set',
                                      'maintenance.added', 'maintenance.updated', 'maintenance.deleted',
                                      'document.saved', 'document.deleted',
                                      'appointment.added', 'appointment.updated', 'appointment.deleted', 'appointment.occurrence_confirmed',
                                      'family.chore_added', 'family.chore_pref_set', 'family.goal_added',
                                      'family.spend_limits_set', 'family.fund_added', 'family.fund_contributed',
                                      'family.challenge_added',
                                      'settings.notification_switch_set', 'settings.telegram_unlinked',
                                      'trait.set', 'trait.end',
                                      'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set',
                                      'purchase.received', 'purchase.rated') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if p_occurred_at is not null and p_occurred_at > now() + interval '1 hour' then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end if;

  v_intent := jsonb_build_object(
    'kind', p_kind,
    'client_event_id', p_client_event_id,
    'source', 'manual',
    'payload', p_payload);
  if p_occurred_at is not null then
    v_intent := v_intent || jsonb_build_object('occurred_at', p_occurred_at);
  end if;
  if nullif(btrim(coalesce(p_trace_id, '')), '') is not null then
    v_intent := v_intent || jsonb_build_object('trace_id', btrim(p_trace_id));
  end if;
  return public.zad_commit_intent(v_intent);
end;
$w$;

revoke all on function public.zad_commit_my_intent(text, text, jsonb, timestamptz, text) from public, anon;
grant execute on function public.zad_commit_my_intent(text, text, jsonb, timestamptz, text) to authenticated, service_role;
