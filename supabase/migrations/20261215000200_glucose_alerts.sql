-- بند ٥٠: الطوارئ. قرار الخطر قاعدة ثابتة على حدود المريض نفسه (نفس dangerOf في التطبيق)، مش رأي موديل.
--   * من غير حدود = مفيش تنبيه (ومفيش رقم افتراضي).
--   * المرافق = اللي المريض اختاره بالاسم وعلّم «يجيله إشعار» (للطفل: ولي الأمر). محدش غيرهم.
--   * محدش أكد خلال ١٥ دقيقة ⇒ إخطار تاني مرة واحدة لمرافق من نفس المختارين (التاني لو فيه)، على سكة SOS: لحظة عاجلة.
--   * الإشعار واللحظة من غير أي رقم صحي: «محتاج تتأكد منه».

create or replace function public.zad_glucose_danger(p_value numeric, p_unit text, p_own_unit text, p_low numeric, p_high numeric)
returns text language sql immutable set search_path = public, pg_temp as $$
  select case
           when p_value is null or p_unit is null or p_own_unit is null then null
           when p_low is not null and v <= p_low then 'low'
           when p_high is not null and v >= p_high then 'high'
         end
    from (select case when p_unit = p_own_unit then p_value
                      when p_unit = 'mmol_l' then p_value * 18.016
                      else p_value / 18.016 end as v) x;
$$;
revoke all on function public.zad_glucose_danger(numeric, text, text, numeric, numeric) from public, anon, authenticated;

create table if not exists public.zad_glucose_alerts (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users(id) on delete cascade,
  reading_id   uuid not null references public.zad_glucose_readings(id) on delete cascade,
  kind         text not null check (kind in ('low', 'high')),
  created_at   timestamptz not null default now(),
  acked_by     uuid references auth.users(id) on delete set null,
  acked_at     timestamptz,
  escalated_at timestamptz
);
create index if not exists zad_glucose_alerts_open on public.zad_glucose_alerts (created_at) where acked_at is null;
alter table public.zad_glucose_alerts enable row level security;
revoke all on public.zad_glucose_alerts from anon, authenticated;
grant select on public.zad_glucose_alerts to authenticated;
grant all on public.zad_glucose_alerts to service_role;
drop policy if exists zad_glucose_alerts_own on public.zad_glucose_alerts;
create policy zad_glucose_alerts_own on public.zad_glucose_alerts
  for select to authenticated using (user_id = (select auth.uid()));

-- المرافقين المسموح لهم دلوقتي، بترتيب سلّم SOS (الزوج/الأهل، الأدمن، الأقدم في الاختيار).
create or replace function public.zad_glucose_caregivers(p_owner uuid)
returns uuid[] language sql stable security definer set search_path = public, pg_temp as $$
  select array(
    select v.viewer_id from public.zad_glucose_viewers v
     where v.user_id = p_owner and v.alerts and public.zad_glucose_may_view(v.viewer_id, p_owner)
     order by exists (select 1 from public.family_members m
                       where m.user_id = v.viewer_id and m.member_kind in ('spouse', 'parent')) desc,
              exists (select 1 from public.family_members m where m.user_id = v.viewer_id and m.role = 'admin') desc,
              v.created_at, v.viewer_id);
$$;
revoke all on function public.zad_glucose_caregivers(uuid) from public, anon, authenticated;

create or replace function public.zad_glucose_alert_facts(p_alert uuid, p_owner uuid, p_at timestamptz)
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'alert_id', p_alert, 'patient_user_id', p_owner, 'scheduled_at', p_at,
    'patient_name', coalesce((select nullif(btrim(m.alias), '') from public.family_members m
                               where m.user_id = p_owner order by m.created_at, m.id limit 1), 'فرد من العيلة'),
    'time_zone', (select public.zad_market_timezone(u.country) from public.zad_users u where u.id = p_owner));
$$;
revoke all on function public.zad_glucose_alert_facts(uuid, uuid, timestamptz) from public, anon, authenticated;

create or replace function public.zad_glucose_reading_alert()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  s public.zad_glucose_settings%rowtype;
  v_kind text;
  v_alert uuid;
begin
  select * into s from public.zad_glucose_settings where user_id = new.user_id and enabled;
  if s.user_id is null then return new; end if;
  v_kind := public.zad_glucose_danger(new.value, new.unit, s.unit, s.low_limit, s.high_limit);
  -- قراية قديمة اتزامنت متأخر ماتصحّيش حد. ونداء مفتوح في آخر ١٥ دقيقة لنفس الاتجاه مايتكررش.
  if v_kind is null or new.measured_at < now() - interval '2 hours'
     or exists (select 1 from public.zad_glucose_alerts a
                 where a.user_id = new.user_id and a.kind = v_kind and a.acked_at is null
                   and a.created_at > now() - interval '15 minutes') then
    return new;
  end if;
  insert into public.zad_glucose_alerts (user_id, reading_id, kind) values (new.user_id, new.id, v_kind)
  returning id into v_alert;
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select c, 'urgent_glucose_check', public.zad_glucose_alert_facts(v_alert, new.user_id, new.measured_at),
         'glucose:' || v_alert
    from unnest(public.zad_glucose_caregivers(new.user_id)) c
  on conflict (user_id, dedupe_key) do nothing;
  return new;
end $$;
revoke all on function public.zad_glucose_reading_alert() from public, anon, authenticated;
drop trigger if exists zad_glucose_reading_alert on public.zad_glucose_readings;
create trigger zad_glucose_reading_alert after insert on public.zad_glucose_readings
  for each row execute function public.zad_glucose_reading_alert();

create or replace function public.zad_enqueue_glucose_unacked()
returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare
  a record;
  v_all uuid[];
  v_to uuid;
  n int := 0;
begin
  for a in
    update public.zad_glucose_alerts x set escalated_at = now()
     where x.acked_at is null and x.escalated_at is null
       and x.created_at <= now() - interval '15 minutes' and x.created_at > now() - interval '2 hours'
    returning x.id, x.user_id, x.created_at
  loop
    v_all := public.zad_glucose_caregivers(a.user_id);
    v_to := coalesce(v_all[2], v_all[1]);
    continue when v_to is null;
    insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
    values (v_to, 'urgent_glucose_unacked', public.zad_glucose_alert_facts(a.id, a.user_id, a.created_at),
            'glucose_unacked:' || a.id)
    on conflict (user_id, dedupe_key) do nothing;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function public.zad_enqueue_glucose_unacked() from public, anon, authenticated;
grant execute on function public.zad_enqueue_glucose_unacked() to service_role;

-- وقت الإرسال: لسه مرافق مسموح له، ومحدش أكد.
create or replace function public.zad_glucose_still_relevant(p_viewer uuid, p_facts jsonb)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.zad_glucose_alerts a
     where a.id = (p_facts ->> 'alert_id')::uuid and a.acked_at is null
       and p_viewer = any (public.zad_glucose_caregivers(a.user_id)));
$$;
revoke all on function public.zad_glucose_still_relevant(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.zad_glucose_still_relevant(uuid, jsonb) to service_role;

create or replace function public.zad_glucose_alert_ack(p_alert uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select user_id into v_owner from public.zad_glucose_alerts where id = p_alert;
  if v_owner is null or v_owner = v_uid or not public.zad_glucose_may_view(v_uid, v_owner) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  update public.zad_glucose_alerts set acked_by = v_uid, acked_at = now()
   where user_id = v_owner and acked_at is null;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.zad_glucose_alert_ack(uuid) from public, anon;
grant execute on function public.zad_glucose_alert_ack(uuid) to authenticated;

-- شاشة المرافق: النداءات المفتوحة للناس اللي اختاروني.
create or replace function public.zad_glucose_open_alerts()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('alert_id', a.id, 'user_id', a.user_id, 'kind', a.kind, 'at', a.created_at,
             'name', public.zad_glucose_alert_facts(a.id, a.user_id, a.created_at) ->> 'patient_name',
             'phone', s.contact_phone) order by a.created_at desc)
      from public.zad_glucose_alerts a
      join public.zad_glucose_settings s on s.user_id = a.user_id
     where a.acked_at is null and a.created_at > now() - interval '2 hours'
       and v_uid = any (public.zad_glucose_caregivers(a.user_id))), '[]'::jsonb);
end $$;
revoke all on function public.zad_glucose_open_alerts() from public, anon;
grant execute on function public.zad_glucose_open_alerts() to authenticated;

-- كرون لوحده (مانعيدش تعريف reminders-minutely): التصعيد، وإيقاظ المرسل لو فيه لحظة سكر مستنية.
do $cron$
begin
  if to_regnamespace('cron') is null then
    return; -- قاعدة سكراتش للاختبار
  end if;
  perform cron.schedule(
    'glucose-alerts-minutely',
    '* * * * *',
    $job$
  select public.zad_enqueue_glucose_unacked();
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
    where status = 'pending' and moment in ('urgent_glucose_check', 'urgent_glucose_unacked')
      and created_at > now() - interval '15 minutes'
  );
  $job$
  );
end
$cron$;
