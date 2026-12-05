-- ٧٫٨ «مين في البيت» (المالك ٢٠٢٦-١٢-٠٥).
--   * البالغ بس، وبمفتاح مشاركة مقفول افتراضياً. المشاركة مقفولة أو الحالة أقدم من ١٤ ساعة = «مش معروف» = زي النهارده.
--   * واي فاي البيت: رأس العيلة بيحفظ بصمة BSSID مملّحة لكل عيلة. المقارنة على الموبايل؛ السيرفر مايعرفش الـBSSID ولا أي موقع.
--   * الطوارئ: التوجيه بيزوّد بس — محدش كان بيوصله نداء أو تنبيه سكر بيتشال أو بيتأخر.

create table if not exists public.zad_home_presence (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  share      boolean not null default false,
  state      text check (state in ('home', 'away')),
  source     text check (source in ('wifi', 'gps', 'manual')),
  updated_at timestamptz not null default now()
);
alter table public.zad_home_presence enable row level security;
revoke all on public.zad_home_presence from anon, authenticated;
grant select on public.zad_home_presence to authenticated;
grant all on public.zad_home_presence to service_role;

create table if not exists public.zad_family_wifi (
  family_id  uuid primary key,
  salt       text not null check (char_length(salt) between 16 and 64),
  hash       text not null check (hash ~ '^[0-9a-f]{64}$'),
  set_by     uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.zad_family_wifi enable row level security;
revoke all on public.zad_family_wifi from anon, authenticated;
grant all on public.zad_family_wifi to service_role;

-- دالة definer عشان السياسة ماتلفش على family_members بصلاحيات المتصل.
create or replace function public.zad_presence_family_peer(p_other uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_urgent_is_adult(auth.uid()) and exists (
    select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
     where a.user_id = auth.uid() and b.user_id = p_other);
$$;
revoke all on function public.zad_presence_family_peer(uuid) from public, anon;
grant execute on function public.zad_presence_family_peer(uuid) to authenticated;

drop policy if exists zad_home_presence_read on public.zad_home_presence;
create policy zad_home_presence_read on public.zad_home_presence
  for select to authenticated
  using (user_id = (select auth.uid()) or (share and public.zad_presence_family_peer(user_id)));

-- الحالة الفعلية: 'home' أو 'away' أو null (مش معروف).
create or replace function public.zad_presence_effective(p_who uuid)
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select p.state from public.zad_home_presence p
   where p.user_id = p_who and p.share and p.updated_at > now() - interval '14 hours'
     and public.zad_urgent_is_adult(p_who);
$$;
revoke all on function public.zad_presence_effective(uuid) from public, anon, authenticated;

-- بالغ في البيت وصاحي (zad_user_asleep: نافذة نومه ومافتحش حاجة آخر ٣٠ دقيقة)، من غير p_exclude.
create or replace function public.zad_home_awake_adult(p_family uuid, p_exclude uuid, p_among uuid[] default null)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select m.user_id from public.family_members m
   where m.family_id = p_family and m.user_id is not null and m.user_id is distinct from p_exclude
     and (p_among is null or m.user_id = any (p_among))
     and public.zad_presence_effective(m.user_id) = 'home'
     and not public.zad_user_asleep(m.user_id)
   order by public.zad_user_active_recently(m.user_id) desc,
            (coalesce(m.member_kind, '') in ('spouse', 'parent')) desc,
            (coalesce(m.role, '') = 'admin') desc, m.created_at, m.id
   limit 1;
$$;
revoke all on function public.zad_home_awake_adult(uuid, uuid, uuid[]) from public, anon, authenticated;

-- فيه حد في البيت وكلهم نايمين؟
create or replace function public.zad_home_all_asleep(p_family uuid, p_exclude uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(bool_and(public.zad_user_asleep(m.user_id)), false)
    from public.family_members m
   where m.family_id = p_family and m.user_id is not null and m.user_id is distinct from p_exclude
     and public.zad_presence_effective(m.user_id) = 'home';
$$;
revoke all on function public.zad_home_all_asleep(uuid, uuid) from public, anon, authenticated;

-- رأس العيلة: أقدم أدمن.
create or replace function public.zad_family_head(p_family uuid)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select m.user_id from public.family_members m
   where m.family_id = p_family and m.user_id is not null and m.role = 'admin'
     and public.zad_urgent_is_adult(m.user_id)
   order by m.created_at, m.id limit 1;
$$;
revoke all on function public.zad_family_head(uuid) from public, anon, authenticated;

-- ── زراير التطبيق ───────────────────────────────────────────────────────────
create or replace function public.zad_presence_view()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
  v_me public.zad_home_presence%rowtype;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members where user_id = v_uid order by created_at limit 1;
  if v_family is null or not public.zad_urgent_is_adult(v_uid) then
    return jsonb_build_object('eligible', false);
  end if;
  select * into v_me from public.zad_home_presence where user_id = v_uid;
  return jsonb_build_object(
    'eligible', true,
    'share', coalesce(v_me.share, false),
    'state', public.zad_presence_effective(v_uid),
    'source', v_me.source,
    'updated_at', v_me.updated_at,
    'is_head', exists (select 1 from public.family_members m where m.family_id = v_family and m.user_id = v_uid and m.role = 'admin'),
    'wifi', (select jsonb_build_object('salt', w.salt, 'hash', w.hash) from public.zad_family_wifi w where w.family_id = v_family),
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
               'user_id', m.user_id,
               'name', nullif(btrim(m.alias), ''),
               'state', public.zad_presence_effective(m.user_id),
               -- «نايم»: في البيت وجوه نافذة نومه.
               'sleeping', public.zad_presence_effective(m.user_id) = 'home' and coalesce((
                  select public._zad_quiet_hour_at(u.sleep_bed, u.sleep_wake,
                           extract(hour from now() at time zone public.zad_market_timezone(u.country))::int)
                    from public.zad_users u where u.id = m.user_id), false))
             order by m.created_at, m.id)
        from public.family_members m
        join public.zad_home_presence p on p.user_id = m.user_id and p.share
       where m.family_id = v_family and public.zad_urgent_is_adult(m.user_id)), '[]'::jsonb));
end $$;
revoke all on function public.zad_presence_view() from public, anon;
grant execute on function public.zad_presence_view() to authenticated;

create or replace function public.zad_presence_share(p_on boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_on is true and not public.zad_urgent_is_adult(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  if p_on is true then
    insert into public.zad_home_presence (user_id, share) values (v_uid, true)
    on conflict (user_id) do update set share = true, updated_at = now();
  else
    -- القفل بيمسح الحالة نفسها.
    delete from public.zad_home_presence where user_id = v_uid;
  end if;
  return jsonb_build_object('ok', true, 'on', p_on is true);
end $$;
revoke all on function public.zad_presence_share(boolean) from public, anon;
grant execute on function public.zad_presence_share(boolean) to authenticated;

create or replace function public.zad_presence_set(p_state text, p_source text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if coalesce(p_state, '') not in ('home', 'away', 'unknown') or coalesce(p_source, '') not in ('wifi', 'gps', 'manual') then
    return jsonb_build_object('ok', false, 'reason', 'bad_value');
  end if;
  if not public.zad_urgent_is_adult(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  update public.zad_home_presence
     set state = nullif(p_state, 'unknown'), source = p_source, updated_at = now()
   where user_id = v_uid and share;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_shared'); end if;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.zad_presence_set(text, text) from public, anon;
grant execute on function public.zad_presence_set(text, text) to authenticated;

create or replace function public.zad_presence_wifi_set(p_salt text, p_hash text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members
   where user_id = v_uid and role = 'admin' order by created_at limit 1;
  if v_family is null or not public.zad_urgent_is_adult(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'head_only');
  end if;
  if p_hash is null then
    delete from public.zad_family_wifi where family_id = v_family;
  else
    insert into public.zad_family_wifi (family_id, salt, hash, set_by) values (v_family, p_salt, p_hash, v_uid)
    on conflict (family_id) do update set salt = excluded.salt, hash = excluded.hash, set_by = excluded.set_by, updated_at = now();
  end if;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.zad_presence_wifi_set(text, text) from public, anon;
grant execute on function public.zad_presence_wifi_set(text, text) to authenticated;

-- الفحص الخفيف في الخلفية: مفيش واي فاي خالص ⇒ «مش معروف» (مش «برا»)، للي اتحدد من الواي فاي بس.
create or replace function public.zad_presence_wifi_gone(p_user uuid)
returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare n integer;
begin
  update public.zad_home_presence set state = null, updated_at = now()
   where user_id = p_user and source = 'wifi' and state = 'home';
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.zad_presence_wifi_gone(uuid) from public, anon, authenticated;
grant execute on function public.zad_presence_wifi_gone(uuid) to service_role;

-- الخروج من العيلة بيمسح حالته.
create or replace function public.zad_presence_member_left()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from public.zad_home_presence where user_id = old.user_id;
  return old;
end $$;
revoke all on function public.zad_presence_member_left() from public, anon, authenticated;
drop trigger if exists zad_presence_member_left on public.family_members;
create trigger zad_presence_member_left after delete on public.family_members
  for each row execute function public.zad_presence_member_left();

-- ── الطوارئ ─────────────────────────────────────────────────────────────────
-- SOS: فوراً للبالغ الصاحي في البيت؛ ولو كل اللي في البيت نايمين، لرأس العيلة (لحظة عاجلة بتعدّي ساعات الهدوء).
-- رسالة الشات والاحتياطي بعد ١٥ دقيقة زي ما هما. أي فشل هنا مايوقفش النداء.
create or replace function public.zad_sos_home_route()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_sender uuid;
  v_name text;
  v_to uuid;
  v_all_asleep boolean := false;
begin
  select m.user_id, coalesce(nullif(btrim(m.alias), ''), 'حد من العيلة') into v_sender, v_name
    from public.family_members m where m.id::text = new.sender_id and m.family_id = new.family_id;
  if v_sender is null then return new; end if;
  if exists (select 1 from public.zad_voice_moments v
              where v.moment = 'urgent_sos_unacked' and v.facts ? 'home'
                and v.facts ->> 'sender_user_id' = v_sender::text and v.created_at > now() - interval '15 minutes') then
    return new;
  end if;
  v_to := public.zad_home_awake_adult(new.family_id, v_sender);
  if v_to is null and public.zad_home_all_asleep(new.family_id, v_sender) then
    v_all_asleep := true;
    v_to := nullif(public.zad_family_head(new.family_id), v_sender);
  end if;
  if v_to is null then return new; end if;
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  values (v_to, 'urgent_sos_unacked',
          jsonb_build_object('home', true, 'all_asleep', v_all_asleep, 'message_id', new.id, 'family_id', new.family_id,
            'sender_user_id', v_sender, 'sender_name', v_name, 'scheduled_at', new.created_at,
            'time_zone', (select public.zad_market_timezone(u.country) from public.zad_users u where u.id = v_sender)),
          'urgent_sos_home:' || new.id)
  on conflict (user_id, dedupe_key) do nothing;
  return new;
exception when others then
  raise warning 'zad_sos_home_route: %', sqlerrm;
  return new;
end $$;
revoke all on function public.zad_sos_home_route() from public, anon, authenticated;
drop trigger if exists zad_sos_home_route on public.chat_messages;
create trigger zad_sos_home_route after insert on public.chat_messages
  for each row when (new.message_type = 'SOS') execute function public.zad_sos_home_route();

-- السكر: المرافقين المختارين بياخدوا أول تنبيه كلهم فوراً زي ما هو. متابعة الـ١٥ دقيقة بتروح لمستلمها زي ما هو، ومعاها
-- نسخة للمرافق الصاحي في البيت (أو لرأس العيلة لو هو منهم وكل اللي في البيت نايمين). «المرافقين» هنا = اللي وصلهم أول
-- تنبيه لنفس النداء (طابور اللحظات) — محدش جديد بيعرف، ومن غير ما الدالة تلمس جداول الصحة. وقت الإرسال المُرسِل بيتأكد
-- تاني إنه لسه مسموح له.
create or replace function public.zad_urgent_home_route()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_patient uuid := (new.facts ->> 'patient_user_id')::uuid;
  v_family uuid;
  v_chosen uuid[];
  v_to uuid;
begin
  v_chosen := array(select v.user_id from public.zad_voice_moments v
                     where v.moment = 'urgent_glucose_check' and v.dedupe_key = 'glucose:' || (new.facts ->> 'alert_id'));
  select family_id into v_family from public.family_members where user_id = v_patient order by created_at limit 1;
  if v_family is null or coalesce(array_length(v_chosen, 1), 0) = 0 then return new; end if;
  v_to := public.zad_home_awake_adult(v_family, v_patient, v_chosen);
  if v_to is null and public.zad_home_all_asleep(v_family, v_patient) then
    v_to := public.zad_family_head(v_family);
    if v_to is not null and not v_to = any (v_chosen) then v_to := null; end if;
  end if;
  if v_to is null or v_to = new.user_id then return new; end if;
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  values (v_to, new.moment, new.facts || '{"home": true}'::jsonb, 'glucose_home:' || (new.facts ->> 'alert_id'))
  on conflict (user_id, dedupe_key) do nothing;
  return new;
exception when others then
  raise warning 'zad_urgent_home_route: %', sqlerrm;
  return new;
end $$;
revoke all on function public.zad_urgent_home_route() from public, anon, authenticated;
drop trigger if exists zad_urgent_home_route on public.zad_voice_moments;
create trigger zad_urgent_home_route after insert on public.zad_voice_moments
  for each row when (new.moment = 'urgent_glucose_unacked' and not new.facts ? 'home')
  execute function public.zad_urgent_home_route();

-- من 20261203020000 غير سطر `not v.facts ? 'home'`: نداء البيت الفوري مايلغيش الاحتياطي بعد ١٥ دقيقة.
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
            and not v.facts ? 'home'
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
revoke all on function public.zad_enqueue_sos_unacked() from public, anon, authenticated;
grant execute on function public.zad_enqueue_sos_unacked() to service_role;
