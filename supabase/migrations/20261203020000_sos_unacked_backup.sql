-- E29: طوارئ البيت على SOS الموجود (قرار المالك ٢٠٢٦-١٢-٠٢). نداء محدش أكده في ١٥ دقيقة ⇒ إخطار لبالغ تاني واحد في
-- العيلة، مرة واحدة، باسم اللي بعت. المسؤولية ماتتنقلش.
--   * SOS = صف chat_messages بـmessage_type = 'SOS' (البث للعيلة زي ما هو). SOS القاصر بيتحسب.
--   * التأكيد زرار صريح بس (zad_sos_acks): قراية الرسالة (zad_family_message_receipts) مش تأكيد. بالغ في نفس العيلة
--     غير اللي بعت. التأكيد على نداء بيشمل نداءات نفس الشخص اللي قبله (ساعتين).
--   * البديل: بالغ غير اللي بعت (للقاصر: اللي دعاه الأول، وبعده spouse/parent، الأدمن، الأقدم).
--   * ضغطات ورا بعض (جوه ١٥ دقيقة من اللي اتبلّغ عنه) = إخطار واحد. شباك ساعتين عشان مانبعتش قديم.
--   * zad_urgent_still_relevant = نسخة 20261203000000 + نوع. أمر cron = نسخة 20261203000000 + الدالة الجديدة.

create table if not exists public.zad_sos_acks (
  message_id uuid        not null references public.chat_messages(id) on delete cascade,
  user_id    uuid        not null,
  family_id  uuid        not null,
  acked_at   timestamptz not null default now(),
  primary key (message_id, user_id)
);
create index if not exists idx_zad_sos_acks_family on public.zad_sos_acks (family_id, acked_at desc);
alter table public.zad_sos_acks enable row level security;
drop policy if exists zad_sos_acks_select on public.zad_sos_acks;
create policy zad_sos_acks_select on public.zad_sos_acks
  for select to authenticated using (family_id in (select public.get_my_family_ids()));
revoke all on public.zad_sos_acks from anon, authenticated;
grant select on public.zad_sos_acks to authenticated;

create or replace function public.zad_sos_ack_core(p_user uuid, p_message uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_msg public.chat_messages%rowtype;
  v_name text;
  v_sender uuid;
begin
  select * into v_msg from public.chat_messages where id = p_message and message_type = 'SOS';
  if v_msg.id is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  select m.user_id, nullif(btrim(m.alias), '') into v_sender, v_name
    from public.family_members m where m.id::text = v_msg.sender_id and m.family_id = v_msg.family_id;
  if not public.zad_urgent_is_adult(p_user) or p_user is not distinct from v_sender or not exists (
       select 1 from public.family_members m where m.family_id = v_msg.family_id and m.user_id = p_user) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  insert into public.zad_sos_acks (message_id, user_id, family_id)
  select c.id, p_user, c.family_id from public.chat_messages c
   where c.family_id = v_msg.family_id and c.sender_id = v_msg.sender_id and c.message_type = 'SOS'
     and c.created_at <= v_msg.created_at and c.created_at > v_msg.created_at - interval '2 hours'
  on conflict (message_id, user_id) do nothing;
  return jsonb_build_object('ok', true, 'name', coalesce(v_name, 'حد من العيلة'));
end $$;

-- زرار التطبيق.
create or replace function public.zad_sos_ack(p_message uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  return public.zad_sos_ack_core(auth.uid(), p_message);
end $$;

-- زرار تليجرام: من لحظة المستلم نفسه.
create or replace function public.zad_sos_ack_service(p_user uuid, p_moment uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_message uuid;
begin
  select (facts ->> 'message_id')::uuid into v_message from public.zad_voice_moments
   where id = p_moment and user_id = p_user and moment = 'urgent_sos_unacked';
  if v_message is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  return public.zad_sos_ack_core(p_user, v_message);
end $$;

create or replace function public.zad_sos_backup(p_family uuid, p_sender uuid)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select b.user_id
    from public.family_members a
    join public.family_members b on b.family_id = a.family_id
   where a.family_id = p_family and a.user_id = p_sender and b.user_id <> p_sender
     and public.zad_urgent_is_adult(b.user_id)
   order by (not public.zad_urgent_is_adult(p_sender) and b.user_id is not distinct from a.invited_by) desc,
            (coalesce(b.member_kind, '') in ('spouse', 'parent')) desc,
            (coalesce(b.role, '') = 'admin') desc, b.created_at, b.id
   limit 1;
$$;

create or replace function public.zad_enqueue_sos_unacked()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  c_wait constant interval := interval '15 minutes';
  c_window constant interval := interval '2 hours';
  v_inserted int := 0;
begin
  with due as (
    select distinct on (c.family_id, a.user_id)
           c.id, c.family_id, c.created_at, a.user_id as sender_id,
           coalesce(nullif(btrim(a.alias), ''), 'حد من العيلة') as sender_name,
           public.zad_market_timezone(u.country) as tz
      from public.chat_messages c
      join public.family_members a on a.id::text = c.sender_id and a.family_id = c.family_id and a.user_id is not null
      left join public.zad_users u on u.id = a.user_id
     where c.message_type = 'SOS'
       and c.created_at <= now() - c_wait
       and c.created_at > now() - c_window
       and not exists (select 1 from public.zad_sos_acks k where k.message_id = c.id)
       and not exists (
         select 1 from public.zad_voice_moments v
          where v.moment = 'urgent_sos_unacked'
            and v.created_at > now() - c_window - c_wait
            and v.facts ->> 'family_id' = c.family_id::text
            and v.facts ->> 'sender_user_id' = a.user_id::text
            and c.created_at < (v.facts ->> 'scheduled_at')::timestamptz + c_wait
            and c.created_at > (v.facts ->> 'scheduled_at')::timestamptz - c_wait)
     order by c.family_id, a.user_id, c.created_at, c.id
  ),
  ins as (
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    select b.backup, 'urgent_sos_unacked',
           jsonb_build_object('message_id', d.id, 'family_id', d.family_id, 'sender_user_id', d.sender_id,
             'sender_name', d.sender_name, 'scheduled_at', d.created_at, 'time_zone', d.tz),
           'urgent_sos:' || d.id
      from due d
      cross join lateral (select public.zad_sos_backup(d.family_id, d.sender_id) as backup) b
     where b.backup is not null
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
    when 'child_appointment_check' then
      p_viewer = (public.zad_child_adults((p_facts ->> 'child_user_id')::uuid))[1]
      and (p_facts ->> 'starts_at')::timestamptz > now() - interval '15 minutes'
      and public.zad_child_appointment_open(
        (p_facts ->> 'child_user_id')::uuid, (p_facts ->> 'appointment_id')::uuid, (p_facts ->> 'starts_at')::timestamptz)
    when 'urgent_child_appointment_unconfirmed' then
      p_viewer = (public.zad_child_adults((p_facts ->> 'child_user_id')::uuid))[2]
      and public.zad_child_appointment_open(
        (p_facts ->> 'child_user_id')::uuid, (p_facts ->> 'appointment_id')::uuid, (p_facts ->> 'starts_at')::timestamptz)
    when 'urgent_sos_unacked' then
      p_viewer <> (p_facts ->> 'sender_user_id')::uuid
      and public.zad_urgent_is_adult(p_viewer)
      and exists (select 1 from public.family_members m
                   where m.user_id = p_viewer and m.family_id = (p_facts ->> 'family_id')::uuid)
      and exists (select 1 from public.chat_messages c where c.id = (p_facts ->> 'message_id')::uuid)
      and not exists (select 1 from public.zad_sos_acks k where k.message_id = (p_facts ->> 'message_id')::uuid)
    else false
  end, false);
$$;

revoke all on function public.zad_sos_ack_core(uuid, uuid) from public, anon, authenticated;
revoke all on function public.zad_sos_ack(uuid) from public, anon;
grant execute on function public.zad_sos_ack(uuid) to authenticated;
revoke all on function public.zad_sos_ack_service(uuid, uuid) from public, anon, authenticated;
grant execute on function public.zad_sos_ack_service(uuid, uuid) to service_role;
revoke all on function public.zad_sos_backup(uuid, uuid) from public, anon, authenticated;
revoke all on function public.zad_enqueue_sos_unacked() from public, anon, authenticated;
grant execute on function public.zad_enqueue_sos_unacked() to service_role;

-- نفس أمر cron (20261203000000) + الدالة الجديدة ولحظتها في قايمة الإيقاظ.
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
  select public.zad_enqueue_sos_unacked();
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
      and moment in ('dose_due', 'dose_nudge', 'dose_missed', 'dose_missed_again', 'appointment_soon', 'family_zone_exit', 'family_zone_back', 'family_dose_missed', 'guardian_dose_missed', 'urgent_dose_unconfirmed', 'urgent_appointment_unconfirmed', 'appointment_went_check', 'child_appointment_check', 'urgent_child_appointment_unconfirmed', 'urgent_sos_unacked')
      and created_at > now() - interval '15 minutes'
  );
  $job$
  );
end
$cron$;
