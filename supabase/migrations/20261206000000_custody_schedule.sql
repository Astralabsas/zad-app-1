-- E29 البند ٥ المرحلة ١ (موافقة المالك): جدول إقامة طفل بين بيتين مربوطين.
--
--   * أدمن بالغ في بيت يقترح (family.custody_proposed)، وأدمن بالغ في البيت التاني يوافق على النسخة دي بالظبط
--     (family.custody_confirmed) أو يرفض (family.custody_declined). نفس البيت عمره ما يوافق على اقتراحه.
--     أي طرف يوقف لوحده (family.custody_stopped). التعديل بيفضل معلّق والنسخة المعتمدة شغالة.
--   * الطفل مش صف family_members جديد: كل بيت بيعرّفه بنفسه (member_id لطفل بحسابه في البيت ده، أو اسم بيكتبه). مفيش مطابقة بالاسم بين البيتين.
--   * القاصر أو المتسجل طفل مايشوفش ومايكتبش. الجداول مقفولة (RLS من غير سياسات)، والقراية من zad_custody_view() بس.
--   * فك الربط، أو خروج أي مسؤول عن النسخة (اللي اقترح أو اللي وافق) أو الطفل صاحب الحساب = الجدول بيقف.
--   * الأيام: حرف لكل يوم 'a' (بيت family_a) أو 'b'، ٧ أو ١٤، بادئة من anchor_date. اليوم d من ميعاد التسليم لنفس الميعاد تاني يوم، بمنطقة الجدول.
--   * مفيش تغيير في الإشعارات ولا التصعيد، ولا استثناءات ولا تفويض ولا أداة شات.
--   * zad_intent_family = نسخة 20261203040000 + سطر التحويل. zad_commit_my_intent = نسخة 20261203050000 + الأربع أنواع.
--     zad_export_my_data = نسخة 20261205400000 (رسايل شات العيلة) + قسم custody_schedules.

create table if not exists public.zad_custody_children (
  id          uuid primary key default gen_random_uuid(),
  link_id     uuid not null references public.zad_family_links(id) on delete cascade,
  family_a    uuid not null references public.family_groups(id) on delete cascade,
  family_b    uuid not null references public.family_groups(id) on delete cascade,
  a_member_id uuid references public.family_members(id) on delete set null,
  a_name      text check (a_name is null or length(a_name) between 1 and 60),
  b_member_id uuid references public.family_members(id) on delete set null,
  b_name      text check (b_name is null or length(b_name) between 1 and 60),
  created_at  timestamptz not null default now(),
  constraint zad_custody_children_two_homes check (family_a <> family_b),
  constraint zad_custody_children_one_a check (a_member_id is null or a_name is null),
  constraint zad_custody_children_one_b check (b_member_id is null or b_name is null)
);
create index if not exists zad_custody_children_link on public.zad_custody_children (link_id);
create index if not exists zad_custody_children_a on public.zad_custody_children (family_a);
create index if not exists zad_custody_children_b on public.zad_custody_children (family_b);

create table if not exists public.zad_custody_schedules (
  id              uuid primary key default gen_random_uuid(),
  child_id        uuid not null references public.zad_custody_children(id) on delete cascade,
  version         int not null,
  days            text not null check (days ~ '^[ab]+$' and length(days) in (7, 14)),
  anchor_date     date not null,
  handover_time   time not null,
  timezone        text not null,
  status          text not null default 'pending' check (status in ('pending', 'active', 'declined', 'superseded', 'stopped')),
  proposed_family uuid not null references public.family_groups(id) on delete cascade,
  proposed_by     uuid references auth.users(id) on delete set null,
  decided_family  uuid references public.family_groups(id) on delete cascade,
  decided_by      uuid references auth.users(id) on delete set null,
  stopped_by      uuid references auth.users(id) on delete set null,
  stopped_reason  text check (stopped_reason in ('stopped', 'unlinked', 'admin_left', 'child_left')),
  created_at      timestamptz not null default now(),
  decided_at      timestamptz,
  stopped_at      timestamptz,
  unique (child_id, version)
);
create unique index if not exists zad_custody_schedules_one_pending on public.zad_custody_schedules (child_id) where status = 'pending';
create unique index if not exists zad_custody_schedules_one_active on public.zad_custody_schedules (child_id) where status = 'active';

alter table public.zad_custody_children enable row level security;
alter table public.zad_custody_schedules enable row level security;
revoke all on public.zad_custody_children from anon, authenticated;
revoke all on public.zad_custody_schedules from anon, authenticated;

-- طفل بحسابه في البيت ده.
create or replace function public.zad_custody_is_child_member(p_member uuid, p_family uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.family_members m
     where m.id = p_member and m.family_id = p_family and m.user_id is not null
       and (m.role = 'child' or m.member_kind = 'child' or public.zad_is_minor_user(m.user_id)));
$$;
revoke all on function public.zad_custody_is_child_member(uuid, uuid) from public, anon, authenticated;

-- مين مسؤول في لحظة، وإمتى التسليم الجاي (أول يوم صاحبه بيختلف). داخلية.
create or replace function public.zad_custody_at(p_schedule uuid, p_at timestamptz)
returns table (side text, next_at timestamptz, next_side text)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  s public.zad_custody_schedules%rowtype;
  v_day date;
  v_n int;
  v_side text;
begin
  select * into s from public.zad_custody_schedules where id = p_schedule;
  if s.id is null then return; end if;
  v_n := length(s.days);
  v_day := ((p_at at time zone s.timezone) - (s.handover_time - time '00:00'))::date;
  side := substr(s.days, ((v_day - s.anchor_date) % v_n + v_n) % v_n + 1, 1);
  for k in 1 .. v_n loop
    v_side := substr(s.days, ((v_day + k - s.anchor_date) % v_n + v_n) % v_n + 1, 1);
    if v_side <> side then
      next_side := v_side;
      next_at := ((v_day + k) + s.handover_time) at time zone s.timezone;
      exit;
    end if;
  end loop;
  return next;
end $$;
revoke all on function public.zad_custody_at(uuid, timestamptz) from public, anon, authenticated;

create or replace function public.zad_intent_custody(p_uid uuid, p_kind text, p_payload jsonb)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_link public.zad_family_links%rowtype;
  v_child public.zad_custody_children%rowtype;
  v_row public.zad_custody_schedules%rowtype;
  v_family uuid;
  v_other uuid;
  v_member uuid;
  v_name text;
  v_days text;
  v_time text;
  v_tz text;
  v_anchor date;
  v_child_id uuid;
  v_schedule_id uuid;
  v_link_id uuid;
  v_side text;
begin
  if not exists (select 1 from public.family_members where user_id = p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if public.zad_is_minor_user(p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  if not public.zad_home_link_adult(p_uid)
     or not exists (select 1 from public.family_members m
                     where m.user_id = p_uid and public.zad_home_link_manager(p_uid, m.family_id)) then
    return jsonb_build_object('ok', false, 'reason', 'admins_only');
  end if;

  begin
    v_child_id := (p_payload ->> 'child_id')::uuid;
    v_schedule_id := (p_payload ->> 'schedule_id')::uuid;
    v_link_id := (p_payload ->> 'link_id')::uuid;
    v_member := (p_payload ->> 'child_member_id')::uuid;
  exception when invalid_text_representation then
    return jsonb_build_object('ok', false, 'reason', 'bad_payload');
  end;
  v_name := nullif(btrim(coalesce(p_payload ->> 'child_name', '')), '');

  -- الرابط الأول وبعده الطفل (نفس ترتيب القفل في كل الأنواع).
  if v_schedule_id is not null and p_kind in ('family.custody_confirmed', 'family.custody_declined') then
    select child_id into v_child_id from public.zad_custody_schedules where id = v_schedule_id;
  end if;
  if v_child_id is not null then
    select link_id into v_link_id from public.zad_custody_children where id = v_child_id;
  end if;
  select * into v_link from public.zad_family_links where id = v_link_id for update;
  if v_child_id is not null then
    select * into v_child from public.zad_custody_children where id = v_child_id for update;
  end if;

  -- بيتي = طرف الرابط اللي أنا أدمنه. جدول أو رابط بيوت غيري بيتقرا زي ما هو مش موجود.
  select m.family_id into v_family from public.family_members m
   where m.user_id = p_uid and m.family_id in (v_link.family_id, v_link.other_family_id)
     and public.zad_home_link_manager(p_uid, m.family_id)
   limit 1;
  if v_family is null then
    return jsonb_build_object('ok', false, 'reason', case
      when p_kind in ('family.custody_confirmed', 'family.custody_declined') then 'schedule_not_found'
      when p_payload ? 'child_id' then 'child_not_found'
      else 'link_not_found' end);
  end if;
  v_other := case when v_family = v_link.family_id then v_link.other_family_id else v_link.family_id end;

  if p_kind = 'family.custody_stopped' then
    if v_child.id is null then
      return jsonb_build_object('ok', false, 'reason', 'child_not_found');
    end if;
    update public.zad_custody_schedules
       set status = 'stopped', stopped_by = p_uid, stopped_reason = 'stopped', stopped_at = now()
     where child_id = v_child.id and status in ('pending', 'active');
    select * into v_row from public.zad_custody_schedules where child_id = v_child.id order by version desc limit 1;

  elsif v_link.status <> 'active' then
    return jsonb_build_object('ok', false, 'reason', 'link_not_found');

  elsif p_kind = 'family.custody_proposed' then
    v_days := coalesce(p_payload ->> 'days', '');
    v_time := coalesce(p_payload ->> 'handover', '');
    v_tz := coalesce(p_payload ->> 'timezone', '');
    if v_days !~ '^[ot]+$' or length(v_days) not in (7, 14) then
      return jsonb_build_object('ok', false, 'reason', 'days_invalid');
    elsif position('o' in v_days) = 0 or position('t' in v_days) = 0 then
      return jsonb_build_object('ok', false, 'reason', 'one_sided');
    elsif v_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
      return jsonb_build_object('ok', false, 'reason', 'time_invalid');
    elsif not exists (select 1 from pg_timezone_names where name = v_tz) then
      return jsonb_build_object('ok', false, 'reason', 'timezone_invalid');
    end if;
    begin
      v_anchor := coalesce((p_payload ->> 'anchor')::date, (now() at time zone v_tz)::date);
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'anchor_invalid');
    end;
    if abs(v_anchor - (now() at time zone v_tz)::date) > 400 then
      return jsonb_build_object('ok', false, 'reason', 'anchor_invalid');
    end if;

    if p_payload ? 'child_id' then
      -- تعديل: طفل له نسخة شغالة أو معلّقة.
      if v_child.id is null or not exists (select 1 from public.zad_custody_schedules
                                            where child_id = v_child.id and status in ('pending', 'active')) then
        return jsonb_build_object('ok', false, 'reason', 'child_not_found');
      end if;
    else
      if v_member is not null then
        v_name := null;
        if not public.zad_custody_is_child_member(v_member, v_family) then
          return jsonb_build_object('ok', false, 'reason', 'child_not_found');
        end if;
      elsif v_name is null then
        return jsonb_build_object('ok', false, 'reason', 'child_required');
      elsif length(v_name) > 60 then
        return jsonb_build_object('ok', false, 'reason', 'name_invalid');
      end if;
      -- نفس تعريف بيتي للطفل على نفس الرابط وله نسخة حية = نفس الطفل (ضغطة تانية أو تعديل).
      select c.* into v_child from public.zad_custody_children c
       where c.link_id = v_link.id
         and case when c.family_a = v_family
                  then c.a_member_id = v_member or lower(c.a_name) = lower(v_name)
                  else c.b_member_id = v_member or lower(c.b_name) = lower(v_name) end
         and exists (select 1 from public.zad_custody_schedules s where s.child_id = c.id and s.status in ('pending', 'active'))
       limit 1;
      if v_child.id is null then
        insert into public.zad_custody_children (link_id, family_a, family_b, a_member_id, a_name)
        values (v_link.id, v_family, v_other, v_member, v_name)
        returning * into v_child;
      end if;
    end if;

    v_side := case when v_child.family_a = v_family then 'a' else 'b' end;
    v_days := translate(v_days, 'ot', case when v_side = 'a' then 'ab' else 'ba' end);
    select * into v_row from public.zad_custody_schedules
     where child_id = v_child.id and status = 'pending' and proposed_family = v_family and proposed_by = p_uid
       and days = v_days and anchor_date = v_anchor and handover_time = v_time::time and timezone = v_tz;
    if v_row.id is null then
      update public.zad_custody_schedules set status = 'superseded' where child_id = v_child.id and status = 'pending';
      insert into public.zad_custody_schedules (child_id, version, days, anchor_date, handover_time, timezone,
                                                proposed_family, proposed_by)
      values (v_child.id,
              (select coalesce(max(version), 0) + 1 from public.zad_custody_schedules where child_id = v_child.id),
              v_days, v_anchor, v_time::time, v_tz, v_family, p_uid)
      returning * into v_row;
    end if;

  elsif p_kind in ('family.custody_confirmed', 'family.custody_declined') then
    select * into v_row from public.zad_custody_schedules where id = v_schedule_id for update;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'schedule_not_found');
    elsif v_row.proposed_family = v_family then
      return jsonb_build_object('ok', false, 'reason', 'own_proposal');
    elsif v_row.status = (case when p_kind = 'family.custody_confirmed' then 'active' else 'declined' end)
          and v_row.decided_family = v_family then
      null; -- ضغطة تانية: نفس النتيجة من غير كتابة.
    elsif v_row.status <> 'pending' then
      return jsonb_build_object('ok', false, 'reason', 'stale_version');
    elsif p_kind = 'family.custody_declined' then
      update public.zad_custody_schedules
         set status = 'declined', decided_family = v_family, decided_by = p_uid, decided_at = now()
       where id = v_row.id returning * into v_row;
    else
      if v_row.proposed_by is null or not public.zad_home_link_manager(v_row.proposed_by, v_row.proposed_family) then
        return jsonb_build_object('ok', false, 'reason', 'stale_version');
      end if;
      -- تعريف الطفل في بيتي: مرة واحدة، أول موافقة.
      if v_child.family_b = v_family and v_child.b_member_id is null and v_child.b_name is null then
        if v_member is not null then
          v_name := null;
          if not public.zad_custody_is_child_member(v_member, v_family) then
            return jsonb_build_object('ok', false, 'reason', 'child_not_found');
          end if;
        elsif v_name is null then
          return jsonb_build_object('ok', false, 'reason', 'child_required');
        elsif length(v_name) > 60 then
          return jsonb_build_object('ok', false, 'reason', 'name_invalid');
        end if;
        if exists (select 1 from public.zad_custody_children c
                    where c.link_id = v_link.id and c.id <> v_child.id
                      and case when c.family_a = v_family
                               then c.a_member_id = v_member or lower(c.a_name) = lower(v_name)
                               else c.b_member_id = v_member or lower(c.b_name) = lower(v_name) end
                      and exists (select 1 from public.zad_custody_schedules s
                                   where s.child_id = c.id and s.status in ('pending', 'active'))) then
          return jsonb_build_object('ok', false, 'reason', 'child_exists');
        end if;
        update public.zad_custody_children set b_member_id = v_member, b_name = v_name where id = v_child.id;
      end if;
      update public.zad_custody_schedules set status = 'superseded' where child_id = v_child.id and status = 'active';
      update public.zad_custody_schedules
         set status = 'active', decided_family = v_family, decided_by = p_uid, decided_at = now()
       where id = v_row.id returning * into v_row;
    end if;

  else
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  -- الدفتر: من غير أسماء.
  return jsonb_build_object('ok', true, 'row_id', v_row.id, 'payload',
    jsonb_build_object('row_id', v_row.id, 'child_id', v_row.child_id, 'family_id', v_family, 'before', null,
      'after', jsonb_build_object('id', v_row.id, 'status', v_row.status, 'version', v_row.version)));
end;
$fn$;
revoke all on function public.zad_intent_custody(uuid, text, jsonb) from public, anon, authenticated, service_role;

-- نسخة بعيون بيت: الأيام 'o' (عندنا) و't' (عندهم)، وبادئة الدورة الحالية (نفس الطور، فالشاشة ترجّعها زي ما هي).
create or replace function public.zad_custody_version(p_schedule uuid, p_side text, p_at timestamptz)
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'schedule_id', s.id,
    'version', s.version,
    'days', translate(s.days, case when p_side = 'a' then 'ab' else 'ba' end, 'ot'),
    'cycle_start', s.anchor_date + floor(((p_at at time zone s.timezone)::date - s.anchor_date)::numeric / length(s.days))::int
                                   * length(s.days),
    'handover', to_char(s.handover_time, 'HH24:MI'),
    'timezone', s.timezone)
    from public.zad_custody_schedules s where s.id = p_schedule;
$$;
revoke all on function public.zad_custody_version(uuid, text, timestamptz) from public, anon, authenticated;

-- قراية الشاشة. القاصر والمتسجل طفل: فاضي. المعلّق لأدمن البيتين بس.
create or replace function public.zad_custody_view()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
  v_manage boolean;
  v_empty jsonb := jsonb_build_object('can_manage', false, 'links', '[]'::jsonb, 'my_children', '[]'::jsonb, 'children', '[]'::jsonb);
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members where user_id = v_uid limit 1;
  if v_family is null or not public.zad_home_link_adult(v_uid) then
    return v_empty;
  end if;
  v_manage := public.zad_home_link_manager(v_uid, v_family);
  return jsonb_build_object(
    'can_manage', v_manage,
    'links', coalesce((
      select jsonb_agg(jsonb_build_object('link_id', l.id, 'name',
               (select nullif(btrim(m.alias), '') from public.family_members m
                 where m.user_id = case when l.family_id = v_family then l.accepted_by else l.invited_by end
                   and m.family_id = case when l.family_id = v_family then l.other_family_id else l.family_id end limit 1))
             order by l.created_at, l.id)
        from public.zad_family_links l
       where l.status = 'active' and (l.family_id = v_family or l.other_family_id = v_family)), '[]'::jsonb),
    'my_children', coalesce((
      select jsonb_agg(jsonb_build_object('member_id', m.id, 'name', nullif(btrim(m.alias), '')) order by m.created_at, m.id)
        from public.family_members m
       where v_manage and m.family_id = v_family and public.zad_custody_is_child_member(m.id, v_family)), '[]'::jsonb),
    'children', coalesce((
      select jsonb_agg(jsonb_build_object(
               'child_id', x.id,
               'link_id', x.link_id,
               'home_name', (select nullif(btrim(m.alias), '') from public.family_members m
                              where m.user_id = case when x.link_family = v_family then x.accepted_by else x.invited_by end
                                and m.family_id = x.other_family limit 1),
               'child_name', coalesce(
                  (select nullif(btrim(m.alias), '') from public.family_members m where m.id = x.my_member), x.my_name,
                  (select nullif(btrim(m.alias), '') from public.family_members m where m.id = x.their_member), x.their_name),
               'needs_child', x.my_member is null and x.my_name is null,
               'active', (select public.zad_custody_version(s.id, x.side, now()) || jsonb_build_object(
                                   'today', case when w.side = x.side then 'ours' else 'theirs' end,
                                   'next', to_char(w.next_at at time zone s.timezone, 'YYYY-MM-DD"T"HH24:MI'),
                                   'next_home', case when w.next_side = x.side then 'ours' else 'theirs' end)
                            from public.zad_custody_schedules s, lateral public.zad_custody_at(s.id, now()) w
                           where s.child_id = x.id and s.status = 'active'),
               'pending', (select public.zad_custody_version(s.id, x.side, now())
                                  || jsonb_build_object('mine', s.proposed_family = v_family)
                             from public.zad_custody_schedules s
                            where v_manage and s.child_id = x.id and s.status = 'pending'))
             order by x.created_at, x.id)
        from (
          select c.id, c.link_id, c.created_at, l.family_id as link_family, l.invited_by, l.accepted_by,
                 case when c.family_a = v_family then 'a' else 'b' end as side,
                 case when c.family_a = v_family then c.family_b else c.family_a end as other_family,
                 case when c.family_a = v_family then c.a_member_id else c.b_member_id end as my_member,
                 case when c.family_a = v_family then c.a_name else c.b_name end as my_name,
                 case when c.family_a = v_family then c.b_member_id else c.a_member_id end as their_member,
                 case when c.family_a = v_family then c.b_name else c.a_name end as their_name
            from public.zad_custody_children c
            join public.zad_family_links l on l.id = c.link_id and l.status = 'active'
           where (c.family_a = v_family or c.family_b = v_family)
             and exists (select 1 from public.zad_custody_schedules s
                          where s.child_id = c.id and (s.status = 'active' or (v_manage and s.status = 'pending')))
        ) x), '[]'::jsonb));
end $$;
revoke all on function public.zad_custody_view() from public, anon;
grant execute on function public.zad_custody_view() to authenticated;

-- فك الربط بيوقف الجدول في نفس الترانزاكشن.
create or replace function public.zad_custody_unlinked()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status is distinct from old.status and new.status <> 'active' then
    update public.zad_custody_schedules s
       set status = 'stopped', stopped_reason = 'unlinked', stopped_at = now()
      from public.zad_custody_children c
     where c.id = s.child_id and c.link_id = new.id and s.status in ('pending', 'active');
  end if;
  return new;
end $$;
revoke all on function public.zad_custody_unlinked() from public, anon, authenticated;
drop trigger if exists zad_custody_unlinked on public.zad_family_links;
create trigger zad_custody_unlinked
  after update of status on public.zad_family_links
  for each row execute function public.zad_custody_unlinked();

-- خروج مسؤول (اللي اقترح أو وافق) أو الطفل صاحب الحساب. before: مفتاح set null بيشتغل بعد المسح.
create or replace function public.zad_custody_member_left()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'UPDATE' and new.family_id is not distinct from old.family_id and new.user_id is not distinct from old.user_id then
    return new;
  end if;
  if old.user_id is not null then
    update public.zad_custody_schedules
       set status = 'stopped', stopped_reason = 'admin_left', stopped_at = now()
     where status in ('pending', 'active')
       and ((proposed_by = old.user_id and proposed_family = old.family_id)
         or (decided_by = old.user_id and decided_family = old.family_id));
  end if;
  update public.zad_custody_schedules s
     set status = 'stopped', stopped_reason = 'child_left', stopped_at = now()
    from public.zad_custody_children c
   where c.id = s.child_id and s.status in ('pending', 'active') and (c.a_member_id = old.id or c.b_member_id = old.id);
  return case when tg_op = 'DELETE' then old else new end;
end $$;
revoke all on function public.zad_custody_member_left() from public, anon, authenticated;
drop trigger if exists zad_custody_member_left on public.family_members;
create trigger zad_custody_member_left
  before delete or update of family_id, user_id on public.family_members
  for each row execute function public.zad_custody_member_left();

create or replace function public.zad_intent_family(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_family uuid;
  v_me public.family_members%rowtype;
  v_target public.family_members%rowtype;
  v_assignee uuid;
  v_title text;
  v_amount numeric;
  v_reward numeric;
  v_minutes int;
  v_due text;
  v_month text;
  v_text text;
  v_start timestamptz;
  v_end timestamptz;
  v_event uuid;
  v_date timestamptz;
  v_type text;
  v_season text;
  v_badge text;
  v_daily numeric;
  v_weekly numeric;
  v_dislikes text[];
  v_likes text[];
  v_row_id uuid;
  v_before jsonb;
  v_fund public.sinking_funds%rowtype;
  v_pref public.family_chore_preferences%rowtype;
begin
  if p_kind in ('family.custody_proposed', 'family.custody_confirmed', 'family.custody_declined', 'family.custody_stopped') then
    return public.zad_intent_custody(p_uid, p_kind, p_payload);
  end if;
  if p_kind in ('family.link_invited', 'family.link_accepted', 'family.link_revoked') then
    return public.zad_intent_home_link(p_uid, p_kind, p_payload);
  end if;
  if p_kind not in ('family.chore_added', 'family.chore_pref_set', 'family.goal_added', 'family.spend_limits_set',
                    'family.fund_added', 'family.fund_contributed', 'family.challenge_added') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  -- العيلة: من family_id في النية، أو (للنوعين اللي بيشاوروا على صف) من الصف نفسه. وبتتقفل على عضوية p_uid.
  if p_kind = 'family.spend_limits_set' then
    begin
      select * into v_target from public.family_members where id = (v_payload ->> 'member_id')::uuid;
    exception when others then
      v_target := null;
    end;
    v_family := v_target.family_id;
  elsif p_kind = 'family.fund_contributed' then
    begin
      select * into v_fund from public.sinking_funds where id = (v_payload ->> 'fund_id')::uuid for update;
    exception when others then
      v_fund := null;
    end;
    v_family := v_fund.family_id;
  else
    begin
      v_family := (v_payload ->> 'family_id')::uuid;
    exception when others then
      v_family := null;
    end;
  end if;
  if v_family is not null then
    select * into v_me from public.family_members where family_id = v_family and user_id = p_uid limit 1;
  end if;
  if v_me.id is null then
    -- عيلة غيري بتتقرا زي ما هي مش موجودة.
    return jsonb_build_object('ok', false, 'reason',
      case p_kind when 'family.fund_contributed' then 'fund_not_found'
                  when 'family.spend_limits_set' then 'member_not_found'
                  else 'not_in_family' end);
  end if;

  if p_kind = 'family.chore_added' then
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 1 and 200 then
      return jsonb_build_object('ok', false, 'reason', 'title_invalid');
    end if;
    begin
      v_reward := round(coalesce(nullif(v_payload ->> 'reward', ''), '0')::numeric, 2);
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'reward_invalid');
    end;
    if v_reward < 0 then
      return jsonb_build_object('ok', false, 'reason', 'negative_reward');
    elsif v_reward > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    elsif v_reward > 0 and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'only_admins_set_rewards');
    end if;
    if nullif(v_payload ->> 'minutes', '') is not null then
      begin
        v_minutes := (v_payload ->> 'minutes')::numeric::int;
      exception when others then
        v_minutes := null;
      end;
      if v_minutes is null or v_minutes not between 1 and 600 then
        return jsonb_build_object('ok', false, 'reason', 'minutes_invalid');
      end if;
    end if;
    v_due := nullif(btrim(coalesce(v_payload ->> 'due_date', '')), '');
    if length(coalesce(v_due, '')) > 40 then
      return jsonb_build_object('ok', false, 'reason', 'due_date_invalid');
    end if;
    begin
      v_assignee := (v_payload ->> 'assigned_to')::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'assignee_not_in_family');
    end;
    if v_assignee is null or not exists (select 1 from public.family_members where id = v_assignee and family_id = v_family) then
      return jsonb_build_object('ok', false, 'reason', 'assignee_not_in_family');
    end if;
    insert into public.family_chores (family_id, assigned_to, title, due_date, reward_amount, minutes)
    values (v_family, v_assignee, v_title, v_due, v_reward, v_minutes)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(c) from public.family_chores c where c.id = v_row_id));

  elsif p_kind = 'family.chore_pref_set' then
    begin
      select * into v_target from public.family_members
       where id = (v_payload ->> 'member_id')::uuid and family_id = v_family;
    exception when others then
      v_target := null;
    end;
    if v_target.id is null then
      return jsonb_build_object('ok', false, 'reason', 'member_not_found');
    elsif v_target.user_id is distinct from p_uid and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    end if;
    begin
      v_minutes := (v_payload ->> 'minutes_per_week')::numeric::int;
    exception when others then
      v_minutes := null;
    end;
    if v_minutes is null or v_minutes not between 0 and 2000 then
      return jsonb_build_object('ok', false, 'reason', 'minutes_invalid');
    end if;
    if jsonb_typeof(v_payload -> 'dislikes') is distinct from 'array' or jsonb_typeof(v_payload -> 'likes') is distinct from 'array'
       or jsonb_array_length(v_payload -> 'dislikes') > 20 or jsonb_array_length(v_payload -> 'likes') > 20
       or exists (select 1 from jsonb_array_elements(v_payload -> 'dislikes') e where jsonb_typeof(e) <> 'string' or length(e #>> '{}') > 80)
       or exists (select 1 from jsonb_array_elements(v_payload -> 'likes') e where jsonb_typeof(e) <> 'string' or length(e #>> '{}') > 80) then
      return jsonb_build_object('ok', false, 'reason', 'list_invalid');
    end if;
    select coalesce(array_agg(e #>> '{}'), '{}') into v_dislikes from jsonb_array_elements(v_payload -> 'dislikes') e;
    select coalesce(array_agg(e #>> '{}'), '{}') into v_likes from jsonb_array_elements(v_payload -> 'likes') e;
    select * into v_pref from public.family_chore_preferences where member_id = v_target.id for update;
    insert into public.family_chore_preferences (member_id, family_id, minutes_per_week, dislikes, likes, updated_at)
    values (v_target.id, v_family, v_minutes, v_dislikes, v_likes, now())
    on conflict (member_id) do update
      set minutes_per_week = excluded.minutes_per_week, dislikes = excluded.dislikes, likes = excluded.likes,
          updated_at = excluded.updated_at;
    v_row_id := v_target.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id,
      'before', case when v_pref.member_id is null then null else to_jsonb(v_pref) end,
      'after', (select to_jsonb(p) from public.family_chore_preferences p where p.member_id = v_target.id));

  elsif p_kind = 'family.goal_added' then
    -- أهداف العيلة مقفولة على القاصر (minor_blind_budget، P2.5): الباب بيرفض زي RLS.
    if public.zad_is_minor_user(p_uid) then
      return jsonb_build_object('ok', false, 'reason', 'minor_no_budget');
    end if;
    begin
      v_amount := round((v_payload ->> 'target_amount')::numeric, 2);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    v_month := coalesce(v_payload ->> 'month_year', '');
    if v_month !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' then
      return jsonb_build_object('ok', false, 'reason', 'month_invalid');
    end if;
    v_text := nullif(btrim(coalesce(v_payload ->> 'reward_suggestion', '')), '');
    if length(coalesce(v_text, '')) > 300 then
      return jsonb_build_object('ok', false, 'reason', 'reward_text_too_long');
    end if;
    insert into public.family_goals (family_id, target_amount, current_amount, month_year, reward_suggestion)
    values (v_family, v_amount, 0, v_month, v_text)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(g) from public.family_goals g where g.id = v_row_id));

  elsif p_kind = 'family.spend_limits_set' then
    -- سقف الصرف تحكّم أبوي: أدمن عيلة العضو بس (zad_family_members_guard_update).
    if v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'admins_only');
    end if;
    if not (v_payload ? 'daily' and v_payload ? 'weekly') then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end if;
    begin
      v_daily := round((v_payload ->> 'daily')::numeric, 2);
      v_weekly := round((v_payload ->> 'weekly')::numeric, 2);
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'limit_invalid');
    end;
    if v_daily < 0 or v_weekly < 0 then
      return jsonb_build_object('ok', false, 'reason', 'limit_invalid');
    elsif v_daily > 100000000 or v_weekly > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    v_before := jsonb_build_object('daily_limit', v_target.daily_limit, 'weekly_limit', v_target.weekly_limit);
    update public.family_members set daily_limit = v_daily, weekly_limit = v_weekly where id = v_target.id;
    v_row_id := v_target.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_before,
      'after', jsonb_build_object('id', v_target.id, 'daily_limit', v_daily, 'weekly_limit', v_weekly));

  elsif p_kind = 'family.fund_added' then
    v_title := btrim(coalesce(v_payload ->> 'name', ''));
    if length(v_title) not between 1 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'name_invalid');
    end if;
    begin
      v_amount := round((v_payload ->> 'target_amount')::numeric, 2);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    begin
      v_event := (v_payload ->> 'event_id')::uuid;
      v_date := (v_payload ->> 'target_date')::timestamptz;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end;
    begin
      insert into public.sinking_funds (family_id, name, target_amount, event_id, target_date, created_by)
      values (v_family, v_title, v_amount, v_event, v_date, p_uid)
      returning id into v_row_id;
    exception when foreign_key_violation then
      return jsonb_build_object('ok', false, 'reason', 'event_not_found');
    end;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(f) from public.sinking_funds f where f.id = v_row_id));

  elsif p_kind = 'family.fund_contributed' then
    begin
      v_amount := round((v_payload ->> 'amount')::numeric, 2);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    -- زيادة على الرصيد اللي في السيرفر (مش «الرصيد اللي العميل شافه + المبلغ»): مساهمتين مع بعض ماتضيعوش.
    update public.sinking_funds set current_amount = coalesce(current_amount, 0) + v_amount where id = v_fund.id;
    v_row_id := v_fund.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_fund),
      'after', (select to_jsonb(f) from public.sinking_funds f where f.id = v_row_id));

  else
    -- family.challenge_added
    v_type := coalesce(v_payload ->> 'challenge_type', '');
    if v_type not in ('weekly', 'monthly') then
      return jsonb_build_object('ok', false, 'reason', 'challenge_type_invalid');
    end if;
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 1 and 200 then
      return jsonb_build_object('ok', false, 'reason', 'title_invalid');
    end if;
    begin
      v_amount := round((v_payload ->> 'target_amount')::numeric, 2);
      v_reward := round(coalesce(nullif(v_payload ->> 'reward_amount', ''), '0')::numeric, 2);
      v_start := (v_payload ->> 'start_date')::timestamptz;
      v_end := (v_payload ->> 'end_date')::timestamptz;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_payload');
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_reward < 0 then
      return jsonb_build_object('ok', false, 'reason', 'negative_amount');
    elsif v_amount > 1000000000 or v_reward > 1000000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    elsif v_start is null or v_end is null or v_end <= v_start then
      return jsonb_build_object('ok', false, 'reason', 'dates_invalid');
    elsif v_reward > 0 and v_me.role is distinct from 'admin' then
      return jsonb_build_object('ok', false, 'reason', 'only_admins_set_rewards');
    end if;
    v_season := nullif(v_payload ->> 'season_key', '');
    v_badge := nullif(v_payload ->> 'badge', '');
    if v_season is not null and v_season !~ '^[a-z0-9_]{2,40}$' then
      return jsonb_build_object('ok', false, 'reason', 'season_invalid');
    elsif v_badge is not null and length(v_badge) not between 1 and 16 then
      return jsonb_build_object('ok', false, 'reason', 'badge_invalid');
    end if;
    insert into public.family_financial_challenges (family_id, challenge_type, title, target_amount, reward_amount,
                                                    start_date, end_date, is_active, season_key, badge)
    values (v_family, v_type, v_title, v_amount, v_reward, v_start, v_end, true, v_season, v_badge)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(c) from public.family_financial_challenges c where c.id = v_row_id));
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

revoke all on function public.zad_intent_family(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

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
                                      'trait.set', 'trait.end', 'trait.verdict',
                                      'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set',
                                      'purchase.received', 'purchase.rated',
                                      'family.link_invited', 'family.link_accepted', 'family.link_revoked',
                                      'family.custody_proposed', 'family.custody_confirmed', 'family.custody_declined',
                                      'family.custody_stopped') then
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

create or replace function public.zad_export_my_data()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public'
set statement_timeout to '20s'
as $function$
declare
  v_user uuid := auth.uid();
  v_out jsonb := '{}'::jsonb;
  v_rows jsonb;
  v_count int;
  v_cap constant int := 2000;
  v_skip_tables constant text[] := array[
    'dashboard_admins', 'zad_rate_gate', 'zad_turn_gate', 'zad_brain_queue', 'zad_health_daily',
    'zad_device_send_keys', 'zad_fcm_tokens', 'family_typing_status'
  ];
  v_secret_cols constant text[] := array[
    'token', 'purchase_token', 'key_hash', 'fcm_tokens', 'idempotency_key', 'dedupe_hash', 'fuzzy_tokens', 'admin_chat'
  ];
  t record;
begin
  if v_user is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;

  select to_jsonb(u) - v_secret_cols into v_rows from public.zad_users u where u.id = v_user;
  v_out := v_out || jsonb_build_object('zad_users', case when v_rows is null then '[]'::jsonb else jsonb_build_array(v_rows) end);

  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables tb
        on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
     where c.table_schema = 'public' and c.column_name = 'user_id' and c.data_type = 'uuid'
       and c.table_name <> all (v_skip_tables)
     order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(x) - $2), ''[]''::jsonb), count(*)::int
         from (select * from public.%I where user_id = $1 limit %s) x',
      t.table_name, v_cap + 1)
      into v_rows, v_count
      using v_user, v_secret_cols;
    if v_count > 0 then
      if v_count > v_cap then
        v_rows := v_rows - v_cap;  -- الصف الزيادة كان بس عشان نعرف إنه اتقص
        v_out := v_out || jsonb_build_object('_truncated', coalesce(v_out -> '_truncated', '[]'::jsonb) || to_jsonb(t.table_name));
      end if;
      v_out := v_out || jsonb_build_object(t.table_name, v_rows);
    end if;
  end loop;

  select coalesce(jsonb_agg(r), '[]'::jsonb) into v_rows from (
    select jsonb_build_object('text', f.body, 'created_at', f.created_at) as r
      from public.zad_member_trait_facts f where f.subject_user_id = v_user and f.user_id <> v_user
    union all
    select jsonb_build_object('trait_key', w.trait_key, 'verdict', w.verdict, 'decided_at', w.decided_at)
      from public.zad_member_trait_verdicts w where w.subject_user_id = v_user and w.user_id <> v_user
    limit 2000
  ) q;
  if jsonb_array_length(v_rows) > 0 then
    v_out := v_out || jsonb_build_object('member_traits_about_me', v_rows);
  end if;

  -- شات العيلة: sender_id نص (صف عضويته، أو رقم الحساب في القديم) فاللوب فوق مابيشوفوش. رسايله هو بس.
  -- reactions وأصوات التصويت بتاعة غيره مش بياناته.
  select coalesce(jsonb_agg(q.r order by q.at desc), '[]'::jsonb), count(*)::int into v_rows, v_count from (
    select c.created_at as at, jsonb_build_object(
             'id', c.id, 'family_id', c.family_id, 'message', c.message, 'message_type', c.message_type,
             'metadata', case when c.message_type is distinct from 'POLL' then c.metadata end,
             'voice_url', c.voice_url, 'created_at', c.created_at) as r
      from public.chat_messages c
     where c.sender_id = v_user::text
        or c.sender_id in (select f.id::text from public.family_members f where f.user_id = v_user)
     order by c.created_at desc
     limit v_cap + 1
  ) q;
  if v_count > 0 then
    if v_count > v_cap then
      v_rows := v_rows - v_cap;
      v_out := v_out || jsonb_build_object('_truncated', coalesce(v_out -> '_truncated', '[]'::jsonb) || to_jsonb('chat_messages'::text));
    end if;
    v_out := v_out || jsonb_build_object('chat_messages', v_rows);
  end if;

  -- جدول الإقامة: بعين بيت العميل. القاصر والمتسجل طفل مايشوفوش، ومفيش معرفات ناس البيت التاني.
  if public.zad_home_link_adult(v_user) then
    select coalesce(jsonb_agg(r), '[]'::jsonb) into v_rows from (
      select jsonb_build_object(
               'child_name', case when m.family_id = c.family_a
                 then coalesce((select f.alias from public.family_members f where f.id = c.a_member_id), c.a_name)
                 else coalesce((select f.alias from public.family_members f where f.id = c.b_member_id), c.b_name) end,
               'version', s.version, 'status', s.status,
               'days', translate(s.days, case when m.family_id = c.family_a then 'ab' else 'ba' end, 'ot'),
               'anchor_date', s.anchor_date, 'handover_time', s.handover_time, 'timezone', s.timezone,
               'proposed_by_me', s.proposed_by is not distinct from v_user,
               'decided_by_me', s.decided_by is not distinct from v_user,
               'created_at', s.created_at, 'decided_at', s.decided_at, 'stopped_at', s.stopped_at) as r
        from public.family_members m
        join public.zad_custody_children c on m.family_id in (c.family_a, c.family_b)
        join public.zad_custody_schedules s on s.child_id = c.id
       where m.user_id = v_user
       order by s.created_at, s.version
       limit v_cap
    ) q;
    if jsonb_array_length(v_rows) > 0 then
      v_out := v_out || jsonb_build_object('custody_schedules', v_rows);
    end if;
  end if;

  return jsonb_build_object(
    'exported_at', now(),
    'user_id', v_user,
    'row_cap_per_table', v_cap,
    'data', v_out
  );
end;
$function$;

revoke all on function public.zad_export_my_data() from public, anon;
grant execute on function public.zad_export_my_data() to authenticated;
