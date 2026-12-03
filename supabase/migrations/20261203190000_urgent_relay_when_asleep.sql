-- E31-د (قرار المالك ٢٠٢٦-١٢-٠٣): العاجل بس يروح كمان لفرد صاحي من العيلة، وبموافقة النايم من قبل (opt-in، مقفول).
--   * العاجل = urgent_dose_unconfirmed وurgent_appointment_unconfirmed وurgent_child_appointment_unconfirmed وurgent_sos_unacked.
--     غير كده زي ما هو: ساعات الهدوء مابتتغيرش.
--   * النايم مابيخسرش حاجة: لحظته بتتبعت له زي ما هي. اللي بيتعمل نسخة واحدة زيادة لشخص واحد صاحي.
--   * نايم = جوه ساعات هدوءه (نفس quietWindowOf) ومافتحش التطبيق ولا كلّم زاد آخر ٣٠ دقيقة. صاحي = عكس ده.
--   * المستلم لازم يبقى مسموح له يعرف بنفس قواعد اللحظة الأصلية، ويتفحص من تاني وقت الإرسال، ومعاه إن الموافقة لسه شغالة.
--   * خروج النايم من العيلة بيمسح موافقته.

create table if not exists public.zad_urgent_relay_consent (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  enabled    boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.zad_urgent_relay_consent enable row level security;
revoke all on public.zad_urgent_relay_consent from anon, authenticated;

-- زرار التطبيق.
create or replace function public.zad_urgent_relay_setting()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  return jsonb_build_object(
    'eligible', public.zad_urgent_is_adult(v_uid) and exists (select 1 from public.family_members where user_id = v_uid),
    'on', coalesce((select enabled from public.zad_urgent_relay_consent where user_id = v_uid), false));
end $$;

create or replace function public.zad_urgent_relay_set(p_on boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_on is true and not public.zad_urgent_is_adult(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  insert into public.zad_urgent_relay_consent (user_id, enabled) values (v_uid, p_on is true)
  on conflict (user_id) do update set enabled = excluded.enabled, updated_at = now();
  return jsonb_build_object('ok', true, 'on', p_on is true);
end $$;

create or replace function public.zad_urgent_relay_consented(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.zad_urgent_relay_consent where user_id = p_who and enabled);
$$;

create or replace function public.zad_user_active_recently(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.zad_product_events where user_id = p_who and name = 'app_open' and at >= now() - interval '30 minutes')
      or exists (select 1 from public.zad_chat_turns where user_id = p_who and role = 'user' and created_at >= now() - interval '30 minutes');
$$;

create or replace function public.zad_user_asleep(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select not public.zad_user_active_recently(p_who) and coalesce((
    select public._zad_quiet_hour_at(u.sleep_bed, u.sleep_wake,
             extract(hour from now() at time zone public.zad_market_timezone(u.country))::int)
      from public.zad_users u where u.id = p_who), false);
$$;

-- مين ينفع يتقاله، بنفس قواعد اللحظة الأصلية.
create or replace function public.zad_urgent_relay_may(p_viewer uuid, p_moment text, p_facts jsonb)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(case p_moment
    when 'urgent_dose_unconfirmed' then
      public.zad_urgent_may_tell(p_viewer, (p_facts ->> 'patient_user_id')::uuid, 'medicines')
    when 'urgent_appointment_unconfirmed' then
      public.zad_urgent_may_tell(p_viewer, (p_facts ->> 'owner_user_id')::uuid, 'tasks')
    when 'urgent_child_appointment_unconfirmed' then
      public.zad_urgent_is_adult(p_viewer)
      and p_viewer = any (public.zad_child_adults((p_facts ->> 'child_user_id')::uuid))
    when 'urgent_sos_unacked' then
      public.zad_urgent_is_adult(p_viewer)
      and p_viewer <> (p_facts ->> 'sender_user_id')::uuid
      and exists (select 1 from public.family_members m
                   where m.user_id = p_viewer and m.family_id = (p_facts ->> 'family_id')::uuid)
    else false
  end, false);
$$;

-- المُرسِل بينادي عليها قبل ما يبعت اللحظة للمستلم الأصلي. بترجّع مين اتضافت له نسخة، أو null.
create or replace function public.zad_urgent_relay(p_moment uuid)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v public.zad_voice_moments%rowtype;
  v_key text;
  v_to uuid;
begin
  select * into v from public.zad_voice_moments
   where id = p_moment
     and moment in ('urgent_dose_unconfirmed', 'urgent_appointment_unconfirmed',
                    'urgent_child_appointment_unconfirmed', 'urgent_sos_unacked');
  if v.id is null or v.facts ? 'relayed_from' then return null; end if;
  if not public.zad_urgent_relay_consented(v.user_id) or not public.zad_user_asleep(v.user_id) then return null; end if;
  v_key := 'relay:' || coalesce(v.dedupe_key, v.id::text);
  if exists (select 1 from public.zad_voice_moments x where x.moment = v.moment and x.dedupe_key = v_key) then return null; end if;

  select b.user_id into v_to
    from public.family_members a
    join public.family_members b on b.family_id = a.family_id and b.user_id <> a.user_id
   where a.user_id = v.user_id
     and (not v.facts ? 'family_id' or a.family_id = (v.facts ->> 'family_id')::uuid)
     and public.zad_urgent_relay_may(b.user_id, v.moment, v.facts)
     and not public.zad_user_asleep(b.user_id)
   order by public.zad_user_active_recently(b.user_id) desc,
            (coalesce(b.member_kind, '') in ('spouse', 'parent')) desc,
            (coalesce(b.role, '') = 'admin') desc, b.created_at, b.id
   limit 1;
  if v_to is null then return null; end if;

  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  values (v_to, v.moment,
          v.facts || jsonb_build_object('relayed_from', v.user_id, 'relayed_from_name', coalesce(
            (select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = v.user_id order by m.created_at, m.id limit 1),
            'فرد من العيلة')),
          v_key)
  on conflict (user_id, dedupe_key) do nothing;
  return v_to;
end $$;

-- وقت إرسال النسخة: النايم لسه موافق، المستلم لسه مسموح له، والموقف الأصلي لسه مفتوح.
create or replace function public.zad_urgent_relay_relevant(p_viewer uuid, p_moment text, p_facts jsonb)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_urgent_relay_consented((p_facts ->> 'relayed_from')::uuid)
     and public.zad_urgent_relay_may(p_viewer, p_moment, p_facts)
     and public.zad_urgent_still_relevant((p_facts ->> 'relayed_from')::uuid, p_moment, p_facts);
$$;

revoke all on function public.zad_urgent_relay_setting() from public, anon;
grant execute on function public.zad_urgent_relay_setting() to authenticated;
revoke all on function public.zad_urgent_relay_set(boolean) from public, anon;
grant execute on function public.zad_urgent_relay_set(boolean) to authenticated;
revoke all on function public.zad_urgent_relay_consented(uuid) from public, anon, authenticated;
revoke all on function public.zad_user_active_recently(uuid) from public, anon, authenticated;
revoke all on function public.zad_user_asleep(uuid) from public, anon, authenticated;
revoke all on function public.zad_urgent_relay_may(uuid, text, jsonb) from public, anon, authenticated;
revoke all on function public.zad_urgent_relay(uuid) from public, anon, authenticated;
grant execute on function public.zad_urgent_relay(uuid) to service_role;
revoke all on function public.zad_urgent_relay_relevant(uuid, text, jsonb) from public, anon, authenticated;
grant execute on function public.zad_urgent_relay_relevant(uuid, text, jsonb) to service_role;

create or replace function public.zad_urgent_relay_member_left()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'UPDATE' and new.family_id is not distinct from old.family_id then
    return new;
  end if;
  delete from public.zad_urgent_relay_consent where user_id = old.user_id;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
revoke all on function public.zad_urgent_relay_member_left() from public, anon, authenticated;
drop trigger if exists zad_urgent_relay_member_left on public.family_members;
create trigger zad_urgent_relay_member_left
  after delete or update of family_id on public.family_members
  for each row execute function public.zad_urgent_relay_member_left();
