-- E29 البند ٥: التفويض اليدوي المؤقت لمسؤولية طفل بين بيتين.
-- المكتوب (قرارات المالك ٢٠٢٦-١٢-٠٢): «الفرد اللي بين بيتين له مسؤول واحد دايماً، وبينتقل بقرار منه (تفويض مؤقت بضغطة وبتراجع)»،
-- و«المسؤول الأساسي = البيت اللي الطفل مقيم فيه حسب الجدول المؤكد (أو صاحب التفويض النشط)».
--
--   * أدمن بالغ في البيت المسؤول دلوقتي حسب الجدول المعتمد بس يعرض التفويض (family.custody_delegated) لحد آخر يوم يختاره.
--     أدمن البيت التاني يقبل (family.custody_delegation_accepted) أو يرفض (..._declined). أي طرف يلغيه أو ينهيه (..._stopped).
--   * لحد القبول المسؤولية زي ما هي. تفويض شغال = مفيش عرض جديد لحد ما يخلص أو يتلغي.
--   * الجدول وقف (إيقاف، فك ربط، خروج مسؤول أو الطفل) ⇒ التفويض بيقف. خروج اللي عرض أو قبل ⇒ بيقف. تعديل الجدول المعتمد مابيوقفوش.
--   * مفيش مكان بيتخزن: أنهي بيت مسؤول ولحد إمتى بس. القاصر والمتسجل طفل مايشوفش ومايكتبش. الجدول مقفول والقراية من zad_custody_view().
--   * مفيش تغيير في الإشعارات ولا التصعيد.
--   * zad_intent_family وzad_commit_my_intent وzad_custody_view وzad_export_my_data = نسخ 20261206000000 + إضافات التفويض.

create table if not exists public.zad_custody_delegations (
  id              uuid primary key default gen_random_uuid(),
  child_id        uuid not null references public.zad_custody_children(id) on delete cascade,
  from_family     uuid not null references public.family_groups(id) on delete cascade,
  to_family       uuid not null references public.family_groups(id) on delete cascade,
  until_date      date not null,
  ends_at         timestamptz not null,
  status          text not null default 'pending' check (status in ('pending', 'active', 'declined', 'stopped', 'superseded', 'ended')),
  proposed_by     uuid references auth.users(id) on delete set null,
  decided_by      uuid references auth.users(id) on delete set null,
  stopped_by      uuid references auth.users(id) on delete set null,
  stopped_reason  text check (stopped_reason in ('stopped', 'unlinked', 'admin_left', 'child_left')),
  created_at      timestamptz not null default now(),
  decided_at      timestamptz,
  stopped_at      timestamptz,
  constraint zad_custody_delegations_two_homes check (from_family <> to_family)
);
create unique index if not exists zad_custody_delegations_one_live
  on public.zad_custody_delegations (child_id) where status in ('pending', 'active');
create index if not exists zad_custody_delegations_child on public.zad_custody_delegations (child_id);

alter table public.zad_custody_delegations enable row level security;
revoke all on public.zad_custody_delegations from anon, authenticated;

create or replace function public.zad_intent_custody_delegation(p_uid uuid, p_kind text, p_payload jsonb)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_link public.zad_family_links%rowtype;
  v_child public.zad_custody_children%rowtype;
  v_schedule public.zad_custody_schedules%rowtype;
  v_row public.zad_custody_delegations%rowtype;
  v_family uuid;
  v_other uuid;
  v_child_id uuid;
  v_id uuid;
  v_until date;
  v_today date;
  v_ends timestamptz;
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
    v_id := (p_payload ->> 'delegation_id')::uuid;
  exception when invalid_text_representation then
    return jsonb_build_object('ok', false, 'reason', 'bad_payload');
  end;
  if p_kind <> 'family.custody_delegated' then
    select child_id into v_child_id from public.zad_custody_delegations where id = v_id;
  end if;

  -- نفس ترتيب قفل الجدول: الرابط وبعده الطفل.
  select * into v_link from public.zad_family_links
   where id = (select link_id from public.zad_custody_children where id = v_child_id) for update;
  select * into v_child from public.zad_custody_children where id = v_child_id for update;
  select m.family_id into v_family from public.family_members m
   where m.user_id = p_uid and m.family_id in (v_link.family_id, v_link.other_family_id)
     and public.zad_home_link_manager(p_uid, m.family_id)
   limit 1;
  if v_child.id is null or v_family is null then
    return jsonb_build_object('ok', false, 'reason',
      case when p_kind = 'family.custody_delegated' then 'child_not_found' else 'delegation_not_found' end);
  end if;
  v_other := case when v_family = v_link.family_id then v_link.other_family_id else v_link.family_id end;

  select * into v_schedule from public.zad_custody_schedules where child_id = v_child.id and status = 'active';
  update public.zad_custody_delegations set status = 'ended'
   where child_id = v_child.id and status in ('pending', 'active') and ends_at <= now();

  if p_kind = 'family.custody_delegated' then
    if v_link.status <> 'active' or v_schedule.id is null then
      return jsonb_build_object('ok', false, 'reason', 'no_schedule');
    end if;
    v_today := (now() at time zone v_schedule.timezone)::date;
    begin
      v_until := (p_payload ->> 'until')::date;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'until_invalid');
    end;
    if v_until is null or v_until < v_today or v_until - v_today > 400 then
      return jsonb_build_object('ok', false, 'reason', 'until_invalid');
    end if;
    -- لآخر اليوم المختار بمنطقة الجدول.
    v_ends := (v_until + 1)::timestamp at time zone v_schedule.timezone;
    if exists (select 1 from public.zad_custody_delegations where child_id = v_child.id and status = 'active') then
      return jsonb_build_object('ok', false, 'reason', 'delegation_active');
    end if;
    if (select w.side from public.zad_custody_at(v_schedule.id, now()) w)
       is distinct from (case when v_child.family_a = v_family then 'a' else 'b' end) then
      return jsonb_build_object('ok', false, 'reason', 'not_responsible');
    end if;
    select * into v_row from public.zad_custody_delegations
     where child_id = v_child.id and status = 'pending' and from_family = v_family and proposed_by = p_uid
       and until_date = v_until;
    if v_row.id is null then
      update public.zad_custody_delegations set status = 'superseded' where child_id = v_child.id and status = 'pending';
      insert into public.zad_custody_delegations (child_id, from_family, to_family, until_date, ends_at, proposed_by)
      values (v_child.id, v_family, v_other, v_until, v_ends, p_uid)
      returning * into v_row;
    end if;

  else
    select * into v_row from public.zad_custody_delegations where id = v_id for update;
    if p_kind = 'family.custody_delegation_stopped' then
      if v_row.status in ('pending', 'active') then
        update public.zad_custody_delegations
           set status = 'stopped', stopped_by = p_uid, stopped_reason = 'stopped', stopped_at = now()
         where id = v_row.id returning * into v_row;
      end if;
    elsif v_row.from_family = v_family then
      return jsonb_build_object('ok', false, 'reason', 'own_proposal');
    elsif v_row.status = (case when p_kind = 'family.custody_delegation_accepted' then 'active' else 'declined' end)
          and v_row.to_family = v_family then
      null; -- ضغطة تانية.
    elsif v_row.status <> 'pending' then
      return jsonb_build_object('ok', false, 'reason', 'stale_version');
    elsif p_kind = 'family.custody_delegation_declined' then
      update public.zad_custody_delegations set status = 'declined', decided_by = p_uid, decided_at = now()
       where id = v_row.id returning * into v_row;
    elsif p_kind = 'family.custody_delegation_accepted' then
      -- اللي عرض لسه أدمن، وبيته لسه هو المسؤول حسب الجدول: غير كده العرض قديم.
      if v_link.status <> 'active' or v_schedule.id is null or v_row.proposed_by is null
         or not public.zad_home_link_manager(v_row.proposed_by, v_row.from_family)
         or (select w.side from public.zad_custody_at(v_schedule.id, now()) w)
            is distinct from (case when v_child.family_a = v_row.from_family then 'a' else 'b' end) then
        return jsonb_build_object('ok', false, 'reason', 'stale_version');
      end if;
      update public.zad_custody_delegations set status = 'active', decided_by = p_uid, decided_at = now()
       where id = v_row.id returning * into v_row;
    else
      return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
    end if;
  end if;

  return jsonb_build_object('ok', true, 'row_id', v_row.id, 'payload',
    jsonb_build_object('row_id', v_row.id, 'child_id', v_row.child_id, 'family_id', v_family, 'before', null,
      'after', jsonb_build_object('id', v_row.id, 'status', v_row.status, 'until', v_row.until_date)));
end;
$fn$;
revoke all on function public.zad_intent_custody_delegation(uuid, text, jsonb) from public, anon, authenticated, service_role;

-- الجدول المعتمد وقف لأي سبب ⇒ التفويض بيقف معاه.
create or replace function public.zad_custody_delegation_schedule_stopped()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if old.status = 'active' and new.status = 'stopped' then
    update public.zad_custody_delegations
       set status = 'stopped', stopped_by = new.stopped_by, stopped_reason = new.stopped_reason, stopped_at = now()
     where child_id = new.child_id and status in ('pending', 'active');
  end if;
  return new;
end $$;
revoke all on function public.zad_custody_delegation_schedule_stopped() from public, anon, authenticated;
drop trigger if exists zad_custody_delegation_schedule_stopped on public.zad_custody_schedules;
create trigger zad_custody_delegation_schedule_stopped
  after update of status on public.zad_custody_schedules
  for each row execute function public.zad_custody_delegation_schedule_stopped();

-- خروج اللي عرض أو قبل التفويض من بيته. before: مفتاح set null بيشتغل بعد المسح.
create or replace function public.zad_custody_delegation_member_left()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'UPDATE' and new.family_id is not distinct from old.family_id and new.user_id is not distinct from old.user_id then
    return new;
  end if;
  if old.user_id is not null then
    update public.zad_custody_delegations
       set status = 'stopped', stopped_reason = 'admin_left', stopped_at = now()
     where status in ('pending', 'active')
       and ((proposed_by = old.user_id and from_family = old.family_id)
         or (decided_by = old.user_id and to_family = old.family_id));
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
revoke all on function public.zad_custody_delegation_member_left() from public, anon, authenticated;
drop trigger if exists zad_custody_delegation_member_left on public.family_members;
create trigger zad_custody_delegation_member_left
  before delete or update of family_id, user_id on public.family_members
  for each row execute function public.zad_custody_delegation_member_left();

-- قراية الشاشة. القاصر والمتسجل طفل: فاضي. المعلّق لأدمن البيتين بس.
-- 'delegation': التفويض الشغال (لبالغي البيتين) أو المعلّق (للأدمن). 'can_delegate': بيتي هو المسؤول دلوقتي ومفيش تفويض شغال.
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
                            where v_manage and s.child_id = x.id and s.status = 'pending'),
               'delegation', (select jsonb_build_object('delegation_id', d.id, 'status', d.status, 'until', d.until_date,
                                       'ours', d.to_family = v_family, 'mine', d.from_family = v_family)
                                from public.zad_custody_delegations d
                               where d.child_id = x.id and d.ends_at > now()
                                 and (d.status = 'active' or (v_manage and d.status = 'pending'))),
               'can_delegate', v_manage
                 and not exists (select 1 from public.zad_custody_delegations d
                                  where d.child_id = x.id and d.ends_at > now() and d.status in ('pending', 'active'))
                 and exists (select 1 from public.zad_custody_schedules s, lateral public.zad_custody_at(s.id, now()) w
                              where s.child_id = x.id and s.status = 'active' and w.side = x.side))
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
  if p_kind in ('family.custody_delegated', 'family.custody_delegation_accepted', 'family.custody_delegation_declined',
                'family.custody_delegation_stopped') then
    return public.zad_intent_custody_delegation(p_uid, p_kind, p_payload);
  end if;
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
                                      'family.custody_stopped',
                                      'family.custody_delegated', 'family.custody_delegation_accepted',
                                      'family.custody_delegation_declined', 'family.custody_delegation_stopped') then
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

    select coalesce(jsonb_agg(r), '[]'::jsonb) into v_rows from (
      select jsonb_build_object(
               'child_name', case when m.family_id = c.family_a
                 then coalesce((select f.alias from public.family_members f where f.id = c.a_member_id), c.a_name)
                 else coalesce((select f.alias from public.family_members f where f.id = c.b_member_id), c.b_name) end,
               'responsible', case when d.to_family = m.family_id then 'ours' else 'theirs' end,
               'until', d.until_date, 'status', d.status,
               'proposed_by_me', d.proposed_by is not distinct from v_user,
               'decided_by_me', d.decided_by is not distinct from v_user,
               'created_at', d.created_at, 'decided_at', d.decided_at, 'stopped_at', d.stopped_at) as r
        from public.family_members m
        join public.zad_custody_children c on m.family_id in (c.family_a, c.family_b)
        join public.zad_custody_delegations d on d.child_id = c.id
       where m.user_id = v_user
       order by d.created_at, d.id
       limit v_cap
    ) q;
    if jsonb_array_length(v_rows) > 0 then
      v_out := v_out || jsonb_build_object('custody_delegations', v_rows);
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
