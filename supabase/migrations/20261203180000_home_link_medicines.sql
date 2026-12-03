-- E29 (قرار المالك ٢٠٢٦-١٢-٠٣): دوا البيت التاني يشوفه اللي صاحب الدوا يختاره بالاسم، وبعد ضغطة منه. كل حاجة مقفولة افتراضياً.
--   * الصف = (رابط، صاحب الدوا، شخص واحد من البيت التاني). مفيش «كل البيت» ولا افتراضي مفتوح.
--   * القراية من zad_home_link_meds() بس (definer): مفيش سياسة على zad_pharmacy_items ولا على الجدول ده، وكل الشروط بتتفحص
--     من تاني وقت القراية: الرابط active بين نفس البيتين، الاتنين لسه في بيوتهم، والاتنين بالغين.
--   * اللي بيطلع: اسم الدوا والجرعة المكتوبة والمواعيد و«لمين». ولا رصيد ولا كمية ولا سعر ولا صرف. is_private مايطلعش، ولا دوا
--     بتاع بالغ تاني له حساب (هو ما وافقش).
--   * القاصر (أو المتسجل طفل) مايشاركش ومايشوفش.
--   * فك الربط، أو شيل المشاركة، أو خروج أي طرف من بيته = القفل في نفس الترانزاكشن، والصف بيتمسح (الرجوع محتاج ضغطة جديدة).
--   * البيت التاني بيتبلّغ (app_notifications) لما كوده يتقبل ولما الربط يتفك. فشل الإشعار مايوقفش الفك.

create table if not exists public.zad_home_link_med_shares (
  link_id       uuid not null references public.zad_family_links(id) on delete cascade,
  owner_id      uuid not null references auth.users(id) on delete cascade,
  viewer_id     uuid not null references auth.users(id) on delete cascade,
  owner_family  uuid not null references public.family_groups(id) on delete cascade,
  viewer_family uuid not null references public.family_groups(id) on delete cascade,
  created_at    timestamptz not null default now(),
  primary key (link_id, owner_id, viewer_id),
  constraint zad_home_link_med_shares_two_people check (owner_id <> viewer_id),
  constraint zad_home_link_med_shares_two_homes check (owner_family <> viewer_family)
);
create index if not exists zad_home_link_med_shares_viewer on public.zad_home_link_med_shares (viewer_id);
alter table public.zad_home_link_med_shares enable row level security;
revoke all on public.zad_home_link_med_shares from anon, authenticated;

create or replace function public.zad_home_link_adult(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and not public.zad_is_minor_user(p_who)
     and not exists (select 1 from public.family_members where user_id = p_who and member_kind = 'child');
$$;

create or replace function public.zad_home_member(p_who uuid, p_family uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.family_members where user_id = p_who and family_id = p_family);
$$;

-- الرابط active وبيوصّل البيتين دول بالظبط.
create or replace function public.zad_home_link_joins(p_link uuid, p_a uuid, p_b uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.zad_family_links l
                  where l.id = p_link and l.status = 'active'
                    and ((l.family_id = p_a and l.other_family_id = p_b) or (l.family_id = p_b and l.other_family_id = p_a)));
$$;

-- الضغطة: صاحب الدوا (auth.uid()) بيفتح أو يقفل لشخص واحد. القفل مالوش شروط.
create or replace function public.zad_home_link_meds_set(p_link uuid, p_viewer uuid, p_on boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_link public.zad_family_links%rowtype;
  v_mine uuid;
  v_theirs uuid;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_on is not true then
    delete from public.zad_home_link_med_shares where link_id = p_link and owner_id = v_uid and viewer_id = p_viewer;
    return jsonb_build_object('ok', true, 'on', false);
  end if;
  if not public.zad_home_link_adult(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  select * into v_link from public.zad_family_links where id = p_link and status = 'active' for share;
  if v_link.id is not null and public.zad_home_member(v_uid, v_link.family_id) then
    v_mine := v_link.family_id; v_theirs := v_link.other_family_id;
  elsif v_link.id is not null and public.zad_home_member(v_uid, v_link.other_family_id) then
    v_mine := v_link.other_family_id; v_theirs := v_link.family_id;
  end if;
  -- رابط بيوت غيري أو متفكوك بيتقرا زي ما هو مش موجود.
  if v_mine is null then
    return jsonb_build_object('ok', false, 'reason', 'link_not_found');
  end if;
  if p_viewer is null or p_viewer = v_uid or not public.zad_home_member(p_viewer, v_theirs)
     or public.zad_home_member(p_viewer, v_mine) or not public.zad_home_link_adult(p_viewer) then
    return jsonb_build_object('ok', false, 'reason', 'person_not_allowed');
  end if;
  insert into public.zad_home_link_med_shares (link_id, owner_id, viewer_id, owner_family, viewer_family)
  values (p_link, v_uid, p_viewer, v_mine, v_theirs)
  on conflict (link_id, owner_id, viewer_id) do update
    set owner_family = excluded.owner_family, viewer_family = excluded.viewer_family;
  return jsonb_build_object('ok', true, 'on', true);
end $$;

-- قراية الشاشة: «مين في البيت التاني ينفع أختاره» و«أدوية اتشاركت معايا».
create or replace function public.zad_home_link_meds()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_empty jsonb := jsonb_build_object('links', '[]'::jsonb, 'shared_with_me', '[]'::jsonb);
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if not public.zad_home_link_adult(v_uid) then
    return v_empty;
  end if;
  return jsonb_build_object(
    'links', coalesce((
      select jsonb_agg(jsonb_build_object('link_id', s.id, 'people', s.people) order by s.created_at, s.id)
        from (
          select l.id, l.created_at, (
                   select jsonb_agg(jsonb_build_object(
                            'user_id', p.user_id,
                            'name', nullif(btrim(p.alias), ''),
                            'shared', exists (select 1 from public.zad_home_link_med_shares x
                                               where x.link_id = l.id and x.owner_id = v_uid and x.viewer_id = p.user_id
                                                 and x.owner_family = mine.family_id and x.viewer_family = p.family_id))
                          order by p.created_at, p.id)
                     from public.family_members p
                    where p.family_id = case when l.family_id = mine.family_id then l.other_family_id else l.family_id end
                      and p.user_id is not null and p.user_id <> v_uid
                      and not public.zad_home_member(p.user_id, mine.family_id)
                      and public.zad_home_link_adult(p.user_id)) as people
            from public.family_members mine
            join public.zad_family_links l
              on l.status = 'active' and (l.family_id = mine.family_id or l.other_family_id = mine.family_id)
           where mine.user_id = v_uid
        ) s
       where s.people is not null), '[]'::jsonb),
    'shared_with_me', coalesce((
      select jsonb_agg(jsonb_build_object(
               'link_id', x.link_id,
               'owner_name', (select nullif(btrim(o.alias), '') from public.family_members o
                               where o.user_id = x.owner_id and o.family_id = x.owner_family limit 1),
               'medicines', coalesce((
                 select jsonb_agg(jsonb_build_object(
                          'name', i.name, 'dosage', i.dosage, 'dose_times', i.dose_times, 'for_person', i.for_person)
                        order by i.name, i.id)
                   from public.zad_pharmacy_items i
                  where i.user_id = x.owner_id
                    and not coalesce(i.is_private, false)
                    -- دوا مربوط بفرد بالغ تاني له حساب: مش بتاع صاحب الصيدلية يشاركه.
                    and not exists (
                      select 1 from public.family_members f
                       where f.id = i.family_member_id and f.user_id is not null and f.user_id <> x.owner_id
                         and public.zad_home_link_adult(f.user_id))
                    and not exists (
                      select 1 from public.zad_household_members h
                       where h.user_id = x.owner_id and h.linked_user_id is not null and h.linked_user_id <> x.owner_id
                         and h.archived_at is null and lower(btrim(h.display_name)) = lower(btrim(i.for_person))
                         and public.zad_home_link_adult(h.linked_user_id))), '[]'::jsonb))
             order by x.created_at, x.owner_id)
        from public.zad_home_link_med_shares x
       where x.viewer_id = v_uid
         and public.zad_home_member(v_uid, x.viewer_family)
         and public.zad_home_member(x.owner_id, x.owner_family)
         and not public.zad_home_member(v_uid, x.owner_family)
         and public.zad_home_link_adult(x.owner_id)
         and public.zad_home_link_joins(x.link_id, x.owner_family, x.viewer_family)), '[]'::jsonb));
end $$;

revoke all on function public.zad_home_link_adult(uuid) from public, anon, authenticated;
revoke all on function public.zad_home_member(uuid, uuid) from public, anon, authenticated;
revoke all on function public.zad_home_link_joins(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public.zad_home_link_meds_set(uuid, uuid, boolean) from public, anon;
grant execute on function public.zad_home_link_meds_set(uuid, uuid, boolean) to authenticated;
revoke all on function public.zad_home_link_meds() from public, anon;
grant execute on function public.zad_home_link_meds() to authenticated;

-- خروج أي طرف من بيته = مشاركاته (كصاحب أو كشايف) بتتمسح.
create or replace function public.zad_home_link_meds_member_left()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'UPDATE' and new.family_id is not distinct from old.family_id and new.user_id is not distinct from old.user_id then
    return new;
  end if;
  if old.user_id is not null then
    delete from public.zad_home_link_med_shares
     where (owner_id = old.user_id and owner_family = old.family_id)
        or (viewer_id = old.user_id and viewer_family = old.family_id);
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
revoke all on function public.zad_home_link_meds_member_left() from public, anon, authenticated;
drop trigger if exists zad_home_link_meds_member_left on public.family_members;
create trigger zad_home_link_meds_member_left
  after delete or update of family_id, user_id on public.family_members
  for each row execute function public.zad_home_link_meds_member_left();

-- أحداث الرابط: القفل، وإشعار البيت التاني. (تريجر، من غير ما نعيد تعريف zad_intent_home_link.)
create or replace function public.zad_home_link_event()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_actor uuid;
  v_actor_family uuid;
  v_name text;
begin
  if new.status = old.status then
    return new;
  end if;
  if new.status <> 'active' then
    delete from public.zad_home_link_med_shares where link_id = new.id;
  end if;
  -- كود معلّق اتلغى: مفيش بيت تاني يتبلّغ.
  if not ((old.status = 'pending' and new.status = 'active') or (old.status = 'active' and new.status = 'revoked')) then
    return new;
  end if;
  v_actor := case when new.status = 'active' then new.accepted_by else new.revoked_by end;
  v_actor_family := case
    when new.status = 'active' then new.other_family_id
    when public.zad_home_member(v_actor, new.family_id) then new.family_id
    when public.zad_home_member(v_actor, new.other_family_id) then new.other_family_id
  end;
  v_name := (select nullif(btrim(m.alias), '') from public.family_members m
              where m.user_id = v_actor and m.family_id = v_actor_family limit 1);
  begin
    insert into public.app_notifications (user_id, title, message, is_read, dedupe_key)
    select distinct m.user_id,
           case when new.status = 'active' then 'البيتين اتربطوا' else 'الربط بين البيتين اتفك' end,
           case when new.status = 'active'
                then coalesce('بيت ' || v_name, 'البيت التاني') || ' قبل الربط. الربط لوحده مابيفتحش أي بيانات.'
                else coalesce('بيت ' || v_name, 'البيت التاني') || ' فك الربط. أي أدوية كانت متشاركة بين البيتين اتقفلت.'
           end,
           false,
           'home_link:' || new.id || ':' || new.status
      from public.family_members m
     where m.family_id in (new.family_id, new.other_family_id)
       and m.family_id is distinct from v_actor_family
       and m.user_id is not null
       and public.zad_home_link_adult(m.user_id)
    on conflict do nothing;
  exception when others then
    raise warning 'home link notification failed: %', sqlerrm;
  end;
  return new;
end $$;
revoke all on function public.zad_home_link_event() from public, anon, authenticated;
drop trigger if exists zad_home_link_event on public.zad_family_links;
create trigger zad_home_link_event
  after update of status on public.zad_family_links
  for each row execute function public.zad_home_link_event();
