-- =====================================================
-- وضع الأطفال (U2، ٢٠٢٦-١١-٢٩): جدول المدرسة + قراية شاشة الطفل من RPC بدل الجداول المباشرة.
--  * family_school_timetable: حصص الطفل. القراية: الطفل نفسه أو admin عيلته. مفيش كتابة مباشرة أصلاً (RLS من غير
--    سياسات كتابة + revoke)، الكتابة من zad_set_school_slot / zad_delete_school_slot وهما لـadmin بس.
--  * zad_view_kid_home(p_member_id): وجبة جاهزة لشاشة الطفل: مهامه + حصص النهارده + الأسبوع. الطفل بيشوف نفسه بس،
--    وadmin يشوف طفل في عيلته. من غير أرقام ميزانية ولا صيدلية (مصفوفة الرؤية).
-- weekday = ISO (١ اثنين … ٧ أحد). النهارده بتوقيت القاهرة.
-- =====================================================

create table if not exists public.family_school_timetable (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null,
  member_id uuid not null,
  weekday smallint not null check (weekday between 1 and 7),
  starts_at time not null,
  ends_at time not null,
  subject text not null check (char_length(btrim(subject)) between 1 and 60),
  room text check (room is null or char_length(room) <= 40),
  created_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index if not exists family_school_timetable_member_idx
  on public.family_school_timetable (member_id, weekday, starts_at);

alter table public.family_school_timetable enable row level security;
revoke all on public.family_school_timetable from anon, authenticated;
grant select on public.family_school_timetable to authenticated;

drop policy if exists school_timetable_read on public.family_school_timetable;
create policy school_timetable_read on public.family_school_timetable for select to authenticated
  using (
    member_id in (select id from public.family_members where user_id = (select auth.uid()))
    or exists (select 1 from public.family_members a
                where a.user_id = (select auth.uid()) and a.role = 'admin' and a.family_id = family_school_timetable.family_id)
  );

-- ── الكتابة: admin بس، لطفل (role = 'child') في نفس عيلته ──────────────────────────────────────
create or replace function public.zad_set_school_slot(
  p_member uuid, p_weekday int, p_start time, p_end time, p_subject text, p_room text default null, p_id uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_fam uuid;
  v_id uuid;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select c.family_id into v_fam
    from public.family_members c
    join public.family_members a on a.family_id = c.family_id and a.user_id = v_me and a.role = 'admin'
   where c.id = p_member and c.role = 'child' limit 1;
  if v_fam is null then raise exception 'not_your_child' using errcode = '42501'; end if;
  if p_weekday not between 1 and 7 or p_start is null or p_end is null or p_end <= p_start
     or p_subject is null or char_length(btrim(p_subject)) not between 1 and 60
     or (p_room is not null and char_length(p_room) > 40) then
    raise exception 'invalid_slot' using errcode = '22023';
  end if;
  if p_id is null then
    insert into public.family_school_timetable (family_id, member_id, weekday, starts_at, ends_at, subject, room)
      values (v_fam, p_member, p_weekday, p_start, p_end, btrim(p_subject), nullif(btrim(coalesce(p_room, '')), ''))
      returning id into v_id;
  else
    update public.family_school_timetable
       set weekday = p_weekday, starts_at = p_start, ends_at = p_end,
           subject = btrim(p_subject), room = nullif(btrim(coalesce(p_room, '')), '')
     where id = p_id and member_id = p_member and family_id = v_fam
     returning id into v_id;
    if v_id is null then raise exception 'slot_not_found' using errcode = 'P0002'; end if;
  end if;
  return jsonb_build_object('ok', true, 'id', v_id);
end $$;
revoke all on function public.zad_set_school_slot(uuid, int, time, time, text, text, uuid) from public, anon;
grant execute on function public.zad_set_school_slot(uuid, int, time, time, text, text, uuid) to authenticated;

create or replace function public.zad_delete_school_slot(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_n int;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  delete from public.family_school_timetable t
   where t.id = p_id
     and exists (select 1 from public.family_members a
                  where a.user_id = v_me and a.role = 'admin' and a.family_id = t.family_id);
  get diagnostics v_n = row_count;
  if v_n = 0 then raise exception 'slot_not_found' using errcode = 'P0002'; end if;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.zad_delete_school_slot(uuid) from public, anon;
grant execute on function public.zad_delete_school_slot(uuid) to authenticated;

-- ── القراية: شاشة الطفل ─────────────────────────────────────────────────────────────────────────
-- p_member_id null = أنا. غير null: لازم يكون أنا، أو طفل في عيلة أنا admin فيها.
create or replace function public.zad_view_kid_home(p_member_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_target uuid;
  v_dow int := extract(isodow from (now() at time zone 'Africa/Cairo'))::int;
  v_chores jsonb;
  v_week jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select f.id into v_target from public.family_members f
   where f.user_id = v_me and (p_member_id is null or f.id = p_member_id)
   order by f.created_at, f.id limit 1;
  if v_target is null and p_member_id is not null then
    select c.id into v_target
      from public.family_members c
      join public.family_members a on a.family_id = c.family_id and a.user_id = v_me and a.role = 'admin'
     where c.id = p_member_id and c.role = 'child' limit 1;
  end if;
  if v_target is null then raise exception 'not_allowed' using errcode = '42501'; end if;

  select coalesce(jsonb_agg(to_jsonb(c) order by c.is_completed, c.created_at), '[]'::jsonb) into v_chores
    from public.family_chores c where c.assigned_to = v_target;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', t.id, 'weekday', t.weekday, 'starts_at', to_char(t.starts_at, 'HH24:MI'),
           'ends_at', to_char(t.ends_at, 'HH24:MI'), 'subject', t.subject, 'room', t.room)
         order by t.weekday, t.starts_at), '[]'::jsonb) into v_week
    from public.family_school_timetable t where t.member_id = v_target;

  return jsonb_build_object(
    'ok', true, 'view', 'kid_home', 'member_id', v_target, 'weekday', v_dow,
    'chores', v_chores,
    'timetable_week', v_week,
    'timetable_today', (select coalesce(jsonb_agg(x), '[]'::jsonb) from jsonb_array_elements(v_week) x where (x ->> 'weekday')::int = v_dow),
    'available_actions', '[]'::jsonb);
end $$;
revoke all on function public.zad_view_kid_home(uuid) from public, anon;
grant execute on function public.zad_view_kid_home(uuid) to authenticated;
