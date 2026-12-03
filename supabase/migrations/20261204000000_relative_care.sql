-- أدوية قريب من غير تطبيق: مسؤول واحد عنه، والتذكير بيقول دوا مين (طلب المالك ٢٠٢٦-١٢-٠٣).
--
-- اللي كان موجود: for_person (اسم حر على الدوا، على حساب اللي بيسجّل). التذكير كان بيروح لصاحب الصف من غير ما يقول دوا مين،
-- وأدوية ناس مختلفين بينهم نص ساعة بيتلموا في رسالة واحدة.
--   * zad_relative_care: «المسؤول عن <الاسم>» عند صاحب الصف. مفيش صف = صاحب الصف نفسه. رب الأسرة (admin) بس بيحدد،
--     والمسؤول لازم بالغ في نفس العيلة ولازم يقبل. القاصر لا بيحدد ولا بيتحدد.
--   * zad_enqueue_missed_doses: كل شخص رسالة لوحده، وfacts فيها person وowner_id، وبتروح للمسؤول لو قبل. دوا is_private
--     مابيخرجش من حساب صاحبه.
--   * تنبيه المتابعين (family_dose_missed) مابيتبعتش على دوا قريب: كان هيقول إن صاحب الحساب هو اللي فاتته.
-- مفيش مسار كتابة على الأدوية هنا: تسجيل الجرعة لسه من الباب، على حساب صاحب الدوا (_shared/doseDoor.ts).

create table if not exists public.zad_relative_care (
  owner_id uuid not null references auth.users(id) on delete cascade,
  person text not null check (char_length(btrim(person)) between 1 and 60),
  person_key text generated always as (lower(btrim(person))) stored,
  responsible_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  requested_at timestamptz not null default now(),
  decided_at timestamptz,
  primary key (owner_id, person_key),
  check (owner_id <> responsible_id)
);
create index if not exists zad_relative_care_responsible on public.zad_relative_care (responsible_id, status);

alter table public.zad_relative_care enable row level security;
revoke all on public.zad_relative_care from anon, authenticated;
grant select on public.zad_relative_care to authenticated;
drop policy if exists "relative_care: the two sides read" on public.zad_relative_care;
create policy "relative_care: the two sides read" on public.zad_relative_care for select to authenticated
  using (owner_id = (select auth.uid()) or responsible_id = (select auth.uid()));

-- صاحب الصف رب أسرة، والمسؤول بالغ في نفس العيلة.
create or replace function public.zad_relative_pair_ok(p_owner uuid, p_responsible uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_owner <> p_responsible
     and not public.zad_is_minor_user(p_owner) and not public.zad_is_minor_user(p_responsible)
     and exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                  where a.user_id = p_owner and a.role = 'admin' and b.user_id = p_responsible and b.role <> 'child');
$$;
revoke all on function public.zad_relative_pair_ok(uuid, uuid) from public, anon, authenticated;

-- مين ياخد تذكير دوا <p_person> المسجّل على حساب p_owner.
create or replace function public.zad_dose_recipient(p_owner uuid, p_person text)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(
    (select c.responsible_id from public.zad_relative_care c
      where c.owner_id = p_owner and c.person_key = lower(btrim(p_person)) and c.status = 'accepted'
        and public.zad_relative_pair_ok(p_owner, c.responsible_id)),
    p_owner);
$$;
revoke all on function public.zad_dose_recipient(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_dose_recipient(uuid, text) to service_role;

create or replace function public.zad_relative_set_responsible(p_person text, p_responsible uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_person text := btrim(coalesce(p_person, ''));
  v_old public.zad_relative_care%rowtype;
  v_name text;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_is_minor_user(v_me) then return jsonb_build_object('ok', false, 'reason', 'minor_no_access'); end if;
  if char_length(v_person) not between 1 and 60 then return jsonb_build_object('ok', false, 'reason', 'bad_person'); end if;
  if p_responsible is null or p_responsible = v_me then
    delete from public.zad_relative_care where owner_id = v_me and person_key = lower(v_person);
    return jsonb_build_object('ok', true, 'status', 'self');
  end if;
  if not exists (select 1 from public.family_members where user_id = v_me and role = 'admin') then
    return jsonb_build_object('ok', false, 'reason', 'not_family_head');
  end if;
  if not public.zad_relative_pair_ok(v_me, p_responsible) then
    return jsonb_build_object('ok', false, 'reason', 'bad_responsible');
  end if;
  select * into v_old from public.zad_relative_care where owner_id = v_me and person_key = lower(v_person);
  -- نفس المسؤول وماردش «لأ»: مفيش طلب جديد.
  if found and v_old.responsible_id = p_responsible and v_old.status <> 'declined' then
    return jsonb_build_object('ok', true, 'status', v_old.status);
  end if;
  insert into public.zad_relative_care (owner_id, person, responsible_id)
  values (v_me, v_person, p_responsible)
  on conflict (owner_id, person_key) do update
    set person = excluded.person, responsible_id = excluded.responsible_id, status = 'pending',
        requested_at = now(), decided_at = null;
  select coalesce(nullif(btrim(alias), ''), 'رب الأسرة') into v_name from public.family_members where user_id = v_me limit 1;
  insert into public.app_notifications (user_id, title, message, is_read)
  values (p_responsible, 'طلب مسؤولية من العيلة',
          v_name || ' عايزك تبقى المسؤول عن تذكيرات أدوية ' || v_person || '. افتح «الصيدلية» ووافق أو ارفض.', false);
  return jsonb_build_object('ok', true, 'status', 'pending');
end $$;
revoke all on function public.zad_relative_set_responsible(text, uuid) from public, anon;
grant execute on function public.zad_relative_set_responsible(text, uuid) to authenticated;

-- المسؤول بيقبل أو يرفض (والرفض بعد القبول = انسحاب، والتذكير بيرجع لصاحب الصف).
create or replace function public.zad_relative_respond(p_owner uuid, p_person text, p_accept boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_row public.zad_relative_care%rowtype;
  v_name text;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_is_minor_user(v_me) then return jsonb_build_object('ok', false, 'reason', 'minor_no_access'); end if;
  update public.zad_relative_care
     set status = case when p_accept then 'accepted' else 'declined' end, decided_at = now()
   where owner_id = p_owner and person_key = lower(btrim(p_person)) and responsible_id = v_me
     and (not p_accept or public.zad_relative_pair_ok(p_owner, v_me))
  returning * into v_row;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  select coalesce(nullif(btrim(alias), ''), 'فرد من العيلة') into v_name from public.family_members where user_id = v_me limit 1;
  insert into public.app_notifications (user_id, title, message, is_read)
  values (p_owner, case when p_accept then 'المسؤولية اتقبلت' else 'المسؤولية اترفضت' end,
          case when p_accept then v_name || ' بقى المسؤول عن تذكيرات أدوية ' || v_row.person || '.'
               else v_name || ' مش هيقدر يبقى المسؤول عن ' || v_row.person || '، والتذكيرات هتفضل عندك.' end, false);
  return jsonb_build_object('ok', true, 'status', v_row.status);
end $$;
revoke all on function public.zad_relative_respond(uuid, text, boolean) from public, anon;
grant execute on function public.zad_relative_respond(uuid, text, boolean) to authenticated;

-- اللي الشاشة محتاجاه: أسماء اللي أنا بدير أدويتهم ومسؤول كل واحد، البالغين اللي ينفع أختارهم، والطلبات اللي جاتلي.
-- أسماء الأدوية مش هنا.
create or replace function public.zad_view_relatives()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_head boolean;
  v_adults jsonb;
  v_people jsonb;
  v_mine jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_is_minor_user(v_me) then return jsonb_build_object('ok', false, 'reason', 'minor_no_access'); end if;
  v_head := exists (select 1 from public.family_members where user_id = v_me and role = 'admin');

  select coalesce(jsonb_agg(jsonb_build_object('user_id', x.user_id, 'name', x.name) order by x.name), '[]'::jsonb) into v_adults
    from (select distinct on (b.user_id) b.user_id, coalesce(nullif(btrim(b.alias), ''), 'فرد من العيلة') as name
            from public.family_members b
           where v_head and b.user_id is not null and public.zad_relative_pair_ok(v_me, b.user_id)
           order by b.user_id) x;

  select coalesce(jsonb_agg(jsonb_build_object(
           'person', p.person, 'responsible_id', c.responsible_id, 'status', c.status,
           'responsible_name', (select nullif(btrim(f.alias), '') from public.family_members f where f.user_id = c.responsible_id limit 1))
         order by p.person), '[]'::jsonb) into v_people
    from (
      select distinct on (lower(s.person)) s.person
        from (
          select btrim(for_person) as person from public.zad_pharmacy_items where user_id = v_me
          union all
          select btrim(person) from public.zad_relative_care where owner_id = v_me
        ) s
       where coalesce(s.person, '') <> ''
       order by lower(s.person), s.person
    ) p
    left join public.zad_relative_care c on c.owner_id = v_me and c.person_key = lower(p.person);

  select coalesce(jsonb_agg(jsonb_build_object(
           'owner_id', c.owner_id, 'person', c.person, 'status', c.status,
           'owner_name', (select nullif(btrim(f.alias), '') from public.family_members f where f.user_id = c.owner_id limit 1))
         order by c.requested_at), '[]'::jsonb) into v_mine
    from public.zad_relative_care c
   where c.responsible_id = v_me and c.status <> 'declined' and public.zad_relative_pair_ok(c.owner_id, v_me);

  return jsonb_build_object('ok', true, 'view', 'relatives', 'can_assign', jsonb_array_length(v_adults) > 0,
    'adults', v_adults, 'people', v_people, 'requests', v_mine);
end $$;
revoke all on function public.zad_view_relatives() from public, anon;
grant execute on function public.zad_view_relatives() to authenticated;

-- ── التذكير ─────────────────────────────────────────────────────────────────
-- نسخة 20260926120000 مع: الشخص (for_person، أو اسم فرد العيلة اللي الدوا ليه) جزء من المجموعة، والمستلم = المسؤول.
create or replace function public.zad_enqueue_missed_doses()
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_inserted int := 0;
  v_count int;
begin
  create temporary table if not exists pg_temp.zad_dose_slots (
    user_id uuid, item_id uuid, item_name text, scheduled_at timestamptz, tz text,
    open boolean, anchor timestamptz, last_at timestamptz, person text, recipient uuid
  ) on commit drop;
  truncate pg_temp.zad_dose_slots;

  insert into pg_temp.zad_dose_slots (user_id, item_id, item_name, scheduled_at, tz, open, anchor, last_at, person, recipient)
  with items as (
    select p.*,
           coalesce(
             nullif(btrim(p.for_person), ''),
             (select nullif(btrim(fm.alias), '') from public.family_members fm
               where fm.id = p.family_member_id and fm.user_id is distinct from p.user_id)
           ) as person
      from public.zad_pharmacy_items p
  ),
  slots as (
    select p.user_id, p.id as item_id, p.name as item_name, s.scheduled_at, s.tz, p.person,
           case when p.person is null or coalesce(p.is_private, false) then p.user_id
                else public.zad_dose_recipient(p.user_id, p.person) end as recipient,
           (
             not exists (
               select 1 from public.zad_pharmacy_doses pd
               where pd.user_id = p.user_id and pd.item_id = p.id and pd.status in ('taken', 'skipped')
                 and coalesce(pd.taken_at, pd.scheduled_at) >= s.scheduled_at - interval '3 hours'
             )
             and not exists (
               select 1 from public.zad_dose_log l
               where l.user_id = p.user_id and l.pharmacy_item_id = p.id
                 and l.taken_at >= s.scheduled_at - interval '3 hours'
             )
             and not exists (
               select 1 from public.zad_dose_snoozes sn
               where sn.user_id = p.user_id and sn.item_id = p.id
                 and sn.scheduled_at = s.scheduled_at and sn.snooze_until > now()
             )
           ) as open
    from items p
    join public.zad_users u on u.id = p.user_id
    cross join lateral (select public.zad_market_timezone(u.country) as tz) z
    cross join lateral unnest(string_to_array(p.dose_times, ',')) as t(raw)
    cross join lateral (values (-1), (0), (1)) as d(days_back)
    cross join lateral (
      select z.tz,
             (((now() at time zone z.tz)::date - d.days_back) + btrim(t.raw)::time) at time zone z.tz as scheduled_at
    ) s
    where coalesce(p.dose_times, '') <> ''
      and coalesce(p.has_invalid_dose_time, false) = false
      and (p.remaining_quantity is null or p.remaining_quantity > 0)
      and btrim(t.raw) ~ '^([01]?[0-9]|2[0-3]):[0-5][0-9]$'
      and s.scheduled_at between now() - interval '4 hours' and now() + interval '30 minutes'
      and s.scheduled_at > p.created_at
  ),
  gaps as (
    select *, lag(scheduled_at) over (partition by user_id, person, recipient order by scheduled_at, item_id) as prev
    from slots
  ),
  grouped as (
    select *, sum(case when prev is null or scheduled_at - prev > interval '30 minutes' then 1 else 0 end)
                over (partition by user_id, person, recipient order by scheduled_at, item_id rows unbounded preceding) as grp
    from gaps
  )
  select user_id, item_id, item_name, scheduled_at, tz, open,
         min(scheduled_at) over (partition by user_id, person, recipient, grp) as anchor,
         max(scheduled_at) over (partition by user_id, person, recipient, grp) as last_at,
         person, recipient
  from grouped;

  -- dose_due. أدوية العميل نفسه: نفس المفتاح القديم. دوا قريب: المفتاح فيه الشخص.
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select g.recipient, 'dose_due',
         jsonb_strip_nulls(jsonb_build_object(
           'item_name', g.names, 'item_ids', g.ids, 'scheduled_at', g.anchor, 'time_zone', g.tz,
           'slots', g.slots,
           'schedule_text', case when g.distinct_times > 1 then g.schedule_text end,
           'person', g.person, 'owner_id', case when g.person is not null then g.user_id end
         )),
         'dose_due:' || g.recipient || ':' || floor(extract(epoch from g.anchor))::bigint
           || coalesce(':' || md5(g.user_id::text || g.person), '')
  from (
    select user_id, person, recipient, anchor, tz,
           string_agg(item_name, ' و' order by scheduled_at, item_name) as names,
           jsonb_agg(item_id order by scheduled_at, item_name) as ids,
           jsonb_agg(jsonb_build_object('item_id', item_id, 'scheduled_at', scheduled_at) order by scheduled_at, item_name) as slots,
           string_agg(item_name || ' ' || to_char(scheduled_at at time zone tz, 'HH24:MI'), '، ' order by scheduled_at, item_name) as schedule_text,
           count(distinct scheduled_at) as distinct_times
    from pg_temp.zad_dose_slots
    where open
    group by user_id, person, recipient, anchor, tz
  ) g
  where g.anchor between now() - interval '10 minutes' and now()
  on conflict (user_id, dedupe_key) do nothing;
  get diagnostics v_count = row_count;
  v_inserted := v_inserted + v_count;

  -- تأجيل خلص ولسه الجرعة ماتاخدتش.
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select r.recipient, 'dose_due',
         jsonb_strip_nulls(jsonb_build_object(
           'item_name', r.name, 'item_ids', jsonb_build_array(r.item_id),
           'scheduled_at', r.scheduled_at, 'time_zone', r.tz,
           'slots', jsonb_build_array(jsonb_build_object('item_id', r.item_id, 'scheduled_at', r.scheduled_at)),
           'snoozed', true,
           'person', r.person, 'owner_id', case when r.person is not null then r.user_id end
         )),
         'dose_snooze:' || r.recipient || ':' || r.item_id || ':' || floor(extract(epoch from r.snooze_until))::bigint
  from (
    select x.*, case when x.person is null or x.private then x.user_id
                     else public.zad_dose_recipient(x.user_id, x.person) end as recipient
      from (
        select sn.user_id, sn.item_id, sn.scheduled_at, sn.snooze_until, p.name,
               public.zad_market_timezone(u.country) as tz, coalesce(p.is_private, false) as private,
               coalesce(
                 nullif(btrim(p.for_person), ''),
                 (select nullif(btrim(fm.alias), '') from public.family_members fm
                   where fm.id = p.family_member_id and fm.user_id is distinct from p.user_id)
               ) as person
          from public.zad_dose_snoozes sn
          join public.zad_pharmacy_items p on p.id = sn.item_id and p.user_id = sn.user_id
          left join public.zad_users u on u.id = sn.user_id
         where sn.snooze_until between now() - interval '10 minutes' and now()
           and not exists (
             select 1 from public.zad_pharmacy_doses pd
             where pd.user_id = sn.user_id and pd.item_id = sn.item_id and pd.status in ('taken', 'skipped')
               and coalesce(pd.taken_at, pd.scheduled_at) >= sn.scheduled_at - interval '3 hours'
           )
           and not exists (
             select 1 from public.zad_dose_log l
             where l.user_id = sn.user_id and l.pharmacy_item_id = sn.item_id
               and l.taken_at >= sn.scheduled_at - interval '3 hours'
           )
      ) x
  ) r
  on conflict (user_id, dedupe_key) do nothing;
  get diagnostics v_count = row_count;
  v_inserted := v_inserted + v_count;

  -- متابعة واحدة للمجموعة. «تاني مرة» والسقف لكل شخص لوحده.
  insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
  select g.recipient,
         case when g.missed_today > 0 then 'dose_missed_again' else 'dose_missed' end,
         jsonb_strip_nulls(jsonb_build_object(
           'item_name', g.names, 'item_ids', g.ids, 'scheduled_at', g.anchor, 'time_zone', g.tz,
           'slots', g.slots,
           'person', g.person, 'owner_id', case when g.person is not null then g.user_id end
         )),
         'dose_missed:' || g.recipient || ':' || floor(extract(epoch from g.anchor))::bigint
           || coalesce(':' || md5(g.user_id::text || g.person), '')
  from (
    select x.user_id, x.person, x.recipient, x.anchor, x.tz, max(x.last_at) as last_at,
           string_agg(x.item_name, ' و' order by x.scheduled_at, x.item_name) as names,
           jsonb_agg(x.item_id order by x.scheduled_at, x.item_name) as ids,
           jsonb_agg(jsonb_build_object('item_id', x.item_id, 'scheduled_at', x.scheduled_at) order by x.scheduled_at, x.item_name) as slots,
           (select count(*) from public.zad_voice_moments m
             where m.user_id = x.recipient and m.moment in ('dose_missed', 'dose_missed_again')
               and coalesce(m.facts ->> 'person', '') = coalesce(x.person, '')
               and m.created_at >= (date_trunc('day', now() at time zone x.tz) at time zone x.tz)) as missed_today
    from pg_temp.zad_dose_slots x
    where x.open
    group by x.user_id, x.person, x.recipient, x.anchor, x.tz
  ) g
  where g.last_at between now() - interval '3 hours' and now() - interval '60 minutes'
    and g.missed_today < 3
  on conflict (user_id, dedupe_key) do nothing;
  get diagnostics v_count = row_count;
  v_inserted := v_inserted + v_count;

  return v_inserted;
end;
$function$;

-- متابعين صاحب الحساب مايتقالهمش إنه فاتته جرعة قريبه.
drop trigger if exists zad_family_dose_missed_fanout on public.zad_voice_moments;
create trigger zad_family_dose_missed_fanout
  after insert on public.zad_voice_moments
  for each row
  when (new.moment in ('dose_missed', 'dose_missed_again') and (new.facts ->> 'person') is null)
  execute function public.zad_family_dose_missed_fanout();
