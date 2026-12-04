-- E29: ربط بيتين (عيلتين) بموافقة الطرفين من غير دمج (قرار المالك ٢٠٢٦-١٢-٠٢).
--
--   * أدمن بالغ في بيت بيعمل كود (family.link_invited)، وأدمن بالغ في البيت التاني بيقبله صراحة (family.link_accepted)،
--     وأي طرف يلغي في أي وقت (family.link_revoked). الكتابة من الباب بس، والعيلة من عضوية p_uid مش من العميل.
--   * الربط مابيفتحش أي بيانات: مفيش سياسة ولا دالة عرض بتقرا الجدول ده. get_my_family_ids() زي ما هي. صلاحيات كل نوع
--     بيانات على الرابط شريحة تانية، والافتراضي مقفول. الاستثناء الوحيد: اسم (alias) اللي دعا/قبل، عشان البيوت تتفرق.
--   * مش zad_family_shares: دي بين فردين جوه عيلة واحدة. ومش family_groups.invite_code: ده بيدخّل العضوية.
--   * كود LINK-xxxxxxxxxx: مرة واحدة، ٧ أيام، وأقصى ٥ معلّقين للبيت. بيموت لو اللي عمله مابقاش أدمن بالغ. الكود مش في
--     دفتر الأحداث ومش مقروء من الجدول (صلاحية أعمدة): zad_home_links() بترجّعه لأدمن بيت الداعي بس.
--   * ١٠ أكواد غلط في الساعة (من zad_guard_events) = too_many_attempts.
--   * zad_intent_family = نسخة 20261129050000 + سطر التحويل. zad_commit_my_intent = نسخة 20261202230000 + التلات أنواع.

create table if not exists public.zad_family_links (
  id              uuid primary key default gen_random_uuid(),
  family_id       uuid not null references public.family_groups(id) on delete cascade,
  other_family_id uuid references public.family_groups(id) on delete cascade,
  code            text not null unique,
  status          text not null default 'pending' check (status in ('pending', 'active', 'revoked')),
  invited_by      uuid not null,
  accepted_by     uuid,
  revoked_by      uuid,
  created_at      timestamptz not null default now(),
  expires_at      timestamptz not null default now() + interval '7 days',
  accepted_at     timestamptz,
  revoked_at      timestamptz,
  constraint zad_family_links_not_self check (other_family_id is distinct from family_id),
  constraint zad_family_links_active_has_two check (status <> 'active' or other_family_id is not null)
);
create unique index if not exists zad_family_links_one_active_pair on public.zad_family_links
  (least(family_id, other_family_id), greatest(family_id, other_family_id)) where status = 'active';
create index if not exists zad_family_links_family on public.zad_family_links (family_id);
create index if not exists zad_family_links_other on public.zad_family_links (other_family_id);

alter table public.zad_family_links enable row level security;
drop policy if exists zad_family_links_select on public.zad_family_links;
create policy zad_family_links_select on public.zad_family_links
  for select to authenticated using (
    family_id in (select public.get_my_family_ids()) or other_family_id in (select public.get_my_family_ids()));
revoke all on public.zad_family_links from anon, authenticated;
grant select (id, family_id, other_family_id, status, created_at, expires_at, accepted_at, revoked_at)
  on public.zad_family_links to authenticated;

-- أدمن بالغ: القاصر (zad_is_minor_user) والفرد المتسجل طفل مايدعيش ولا يقبل ولا يلغي.
create or replace function public.zad_home_link_manager(p_who uuid, p_family uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select not public.zad_is_minor_user(p_who) and exists (
    select 1 from public.family_members
     where user_id = p_who and family_id = p_family and role = 'admin' and member_kind is distinct from 'child');
$$;
revoke all on function public.zad_home_link_manager(uuid, uuid) from public, anon, authenticated;

create or replace function public.zad_intent_home_link(p_uid uuid, p_kind text, p_payload jsonb)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_family uuid;
  v_link public.zad_family_links%rowtype;
  v_code text;
begin
  select family_id into v_family from public.family_members where user_id = p_uid limit 1;
  if v_family is null then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if public.zad_is_minor_user(p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  if not public.zad_home_link_manager(p_uid, v_family) then
    return jsonb_build_object('ok', false, 'reason', 'admins_only');
  end if;

  if p_kind = 'family.link_invited' then
    -- قفل صف البيت: السقف مايتعداش بنداءين مع بعض.
    perform 1 from public.family_groups where id = v_family for update;
    if (select count(*) from public.zad_family_links
         where family_id = v_family and status = 'pending' and expires_at > now()) >= 5 then
      return jsonb_build_object('ok', false, 'reason', 'too_many_codes');
    end if;
    loop
      v_code := 'LINK-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
      exit when not exists (select 1 from public.zad_family_links where code = v_code);
    end loop;
    insert into public.zad_family_links (family_id, code, invited_by)
    values (v_family, v_code, p_uid)
    returning * into v_link;

  elsif p_kind = 'family.link_accepted' then
    if (select count(*) from public.zad_guard_events
         where user_id = p_uid and kind = 'family.link_accepted' and reason = 'invalid_code'
           and created_at > now() - interval '1 hour') >= 10 then
      return jsonb_build_object('ok', false, 'reason', 'too_many_attempts');
    end if;
    v_code := upper(regexp_replace(coalesce(p_payload ->> 'code', ''), '\s', '', 'g'));
    if v_code !~ '^LINK-' then
      v_code := 'LINK-' || v_code;
    end if;
    select * into v_link from public.zad_family_links where code = v_code for update;
    if v_link.id is null then
      return jsonb_build_object('ok', false, 'reason', 'invalid_code');
    elsif v_link.family_id = v_family then
      return jsonb_build_object('ok', false, 'reason', 'self_link');
    elsif v_link.status <> 'pending' then
      return jsonb_build_object('ok', false, 'reason', 'code_used');
    elsif v_link.expires_at <= now() or not public.zad_home_link_manager(v_link.invited_by, v_link.family_id) then
      return jsonb_build_object('ok', false, 'reason', 'code_expired');
    elsif exists (select 1 from public.zad_family_links
                   where status = 'active'
                     and least(family_id, other_family_id) = least(v_link.family_id, v_family)
                     and greatest(family_id, other_family_id) = greatest(v_link.family_id, v_family)) then
      return jsonb_build_object('ok', false, 'reason', 'already_linked');
    end if;
    begin
      update public.zad_family_links
         set other_family_id = v_family, status = 'active', accepted_by = p_uid, accepted_at = now()
       where id = v_link.id;
    exception when unique_violation then
      return jsonb_build_object('ok', false, 'reason', 'already_linked');
    end;

  elsif p_kind = 'family.link_revoked' then
    begin
      select * into v_link from public.zad_family_links
       where id = (p_payload ->> 'link_id')::uuid and (family_id = v_family or other_family_id = v_family)
         for update;
    exception when invalid_text_representation then
      v_link := null;
    end;
    -- رابط بيوت غيري بيتقرا زي ما هو مش موجود.
    if v_link.id is null then
      return jsonb_build_object('ok', false, 'reason', 'link_not_found');
    end if;
    update public.zad_family_links set status = 'revoked', revoked_by = p_uid, revoked_at = now()
     where id = v_link.id and status <> 'revoked';

  else
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  -- الدفتر: من غير الكود.
  return jsonb_build_object('ok', true, 'row_id', v_link.id, 'payload',
    jsonb_build_object('row_id', v_link.id, 'family_id', v_family, 'before', null,
      'after', (select jsonb_build_object('id', l.id, 'status', l.status) from public.zad_family_links l where l.id = v_link.id)));
end;
$fn$;
revoke all on function public.zad_intent_home_link(uuid, text, jsonb) from public, anon, authenticated, service_role;

-- قراية الشاشة. الاسم = alias اللي دعا/قبل في البيت التاني وبس، ولا بيانات غيره. الكود لأدمن بيت الداعي بس.
create or replace function public.zad_home_links()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
  v_manage boolean;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members where user_id = v_uid limit 1;
  if v_family is null then
    return jsonb_build_object('can_manage', false, 'links', '[]'::jsonb);
  end if;
  v_manage := public.zad_home_link_manager(v_uid, v_family);
  return jsonb_build_object('can_manage', v_manage, 'links', coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', l.id,
             'status', l.status,
             'name', (select nullif(btrim(m.alias), '') from public.family_members m
                       where m.user_id = case when l.family_id = v_family then l.accepted_by else l.invited_by end
                         and m.family_id = case when l.family_id = v_family then l.other_family_id else l.family_id end),
             'code', case when l.status = 'pending' and v_manage then l.code end,
             'expires_at', case when l.status = 'pending' then l.expires_at end)
           order by l.created_at, l.id)
      from public.zad_family_links l
     where (l.family_id = v_family or l.other_family_id = v_family)
       and (l.status = 'active' or (l.status = 'pending' and l.expires_at > now()))), '[]'::jsonb));
end $$;
revoke all on function public.zad_home_links() from public, anon;
grant execute on function public.zad_home_links() to authenticated;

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
                                      'trait.set', 'trait.end',
                                      'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set',
                                      'purchase.received', 'purchase.rated',
                                      'family.link_invited', 'family.link_accepted', 'family.link_revoked') then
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
