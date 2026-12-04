-- بند ٥٠ + ٧٫٤ (ZAD_E50_GLUCOSE.md): جداول السكر والأنسولين والحالة الصحية اللي الفرد قالها بنفسه.
--   * مقفول افتراضياً: enabled = false، ومفيش حدود خطر افتراضية (null لحد ما المريض يدخلها من كلام دكتوره).
--   * RLS للمالك بس، ومفيش كتابة مباشرة: الكتابة من الباب (20261215000100).
--   * المشاركة بالاسم: صف لكل (صاحب، شخص). مفيش صف = محدش يشوف. القراية لغير المالك من zad_glucose_overview بس.
--   * المسح: كل عمود شخص cascade على auth.users. التصدير: كل جدول فيه user_id فبيدخل zad_export_my_data لوحده.

create table if not exists public.zad_glucose_settings (
  user_id            uuid primary key references auth.users(id) on delete cascade,
  enabled            boolean not null default false,
  unit               text check (unit in ('mg_dl', 'mmol_l')),
  high_limit         numeric(6, 1) check (high_limit > 0),
  low_limit          numeric(6, 1) check (low_limit > 0),
  doctor_instructions text check (length(doctor_instructions) <= 1000),
  doctor_phone       text check (length(doctor_phone) <= 30),
  emergency_phone    text check (length(emergency_phone) <= 30),
  contact_phone      text check (length(contact_phone) <= 30),
  meal_check_minutes int check (meal_check_minutes between 15 and 360),
  hba1c_every_months int not null default 3 check (hba1c_every_months between 1 and 12),
  last_hba1c_on      date,
  next_checkup_on    date,
  sleep_in_patterns  boolean not null default false,
  updated_at         timestamptz not null default now(),
  constraint zad_glucose_settings_limits_order check (high_limit is null or low_limit is null or high_limit > low_limit)
);

create table if not exists public.zad_glucose_viewers (
  user_id    uuid not null references auth.users(id) on delete cascade,
  viewer_id  uuid not null references auth.users(id) on delete cascade,
  alerts     boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (user_id, viewer_id),
  constraint zad_glucose_viewers_two_people check (user_id <> viewer_id)
);
create index if not exists zad_glucose_viewers_viewer on public.zad_glucose_viewers (viewer_id);

create table if not exists public.zad_glucose_readings (
  id          uuid primary key,
  user_id     uuid not null references auth.users(id) on delete cascade,
  value       numeric(6, 1) not null check (value > 0),
  unit        text not null check (unit in ('mg_dl', 'mmol_l')),
  measured_at timestamptz not null,
  context     text not null default 'other' check (context in ('fasting', 'before_meal', 'after_meal', 'bedtime', 'other')),
  source      text not null default 'manual' check (source in ('manual', 'photo')),
  note        text check (length(note) <= 200),
  created_at  timestamptz not null default now()
);
create index if not exists zad_glucose_readings_user_time on public.zad_glucose_readings (user_id, measured_at desc);

-- من روشتة المريض، هو اللي بيدخلها. زاد مابيحسبش ولا بيقترح رقم هنا.
create table if not exists public.zad_insulin_regimens (
  id             uuid primary key,
  user_id        uuid not null references auth.users(id) on delete cascade,
  insulin_kind   text not null check (insulin_kind in ('meal', 'long')),
  name           text not null check (length(btrim(name)) between 1 and 60),
  units          numeric(5, 1) check (units > 0 and units <= 300),
  times          text[] not null default '{}',
  pen_opened_on  date,
  pen_valid_days int check (pen_valid_days between 1 and 120),
  removed_at     timestamptz,
  updated_at     timestamptz not null default now()
);
create index if not exists zad_insulin_regimens_user on public.zad_insulin_regimens (user_id);

create table if not exists public.zad_insulin_doses (
  id           uuid primary key,
  user_id      uuid not null references auth.users(id) on delete cascade,
  regimen_id   uuid references public.zad_insulin_regimens(id) on delete set null,
  insulin_kind text not null check (insulin_kind in ('meal', 'long')),
  units        numeric(5, 1) not null check (units > 0 and units <= 300),
  taken_at     timestamptz not null,
  site         text check (site in ('abdomen_left', 'abdomen_right', 'thigh_left', 'thigh_right',
                                    'arm_left', 'arm_right', 'buttock_left', 'buttock_right')),
  created_at   timestamptz not null default now()
);
create index if not exists zad_insulin_doses_user_time on public.zad_insulin_doses (user_id, taken_at desc);

create table if not exists public.zad_glucose_meals (
  id         uuid primary key,
  user_id    uuid not null references auth.users(id) on delete cascade,
  eaten_at   timestamptz not null,
  created_at timestamptz not null default now()
);
create index if not exists zad_glucose_meals_user_time on public.zad_glucose_meals (user_id, eaten_at desc);

-- ٧٫٤: اللي الفرد قاله بنفسه بس. مفيش استنتاج.
create table if not exists public.zad_health_context (
  user_id    uuid not null references auth.users(id) on delete cascade,
  condition  text not null check (condition in ('diabetes', 'hypertension', 'allergy', 'pregnancy')),
  note       text check (length(note) <= 120),
  created_at timestamptz not null default now(),
  primary key (user_id, condition)
);

do $$
declare t text;
begin
  foreach t in array array['zad_glucose_settings', 'zad_glucose_viewers', 'zad_glucose_readings', 'zad_insulin_regimens',
                           'zad_insulin_doses', 'zad_glucose_meals', 'zad_health_context'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    execute format('drop policy if exists %I on public.%I', t || '_own', t);
    execute format('create policy %I on public.%I for select to authenticated using (user_id = (select auth.uid()))', t || '_own', t);
  end loop;
end $$;

-- مين ينفع يشوف: الصف موجود، والاتنين لسه في نفس العيلة. للطفل: المسؤول عنه بس.
create or replace function public.zad_glucose_may_view(p_viewer uuid, p_owner uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_viewer is not null and p_owner is not null and (
    p_viewer = p_owner
    or (exists (select 1 from public.zad_glucose_viewers v where v.user_id = p_owner and v.viewer_id = p_viewer)
        and exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                     where a.user_id = p_owner and b.user_id = p_viewer)
        and (public.zad_urgent_is_adult(p_owner) or p_viewer = any (public.zad_child_adults(p_owner)))));
$$;
revoke all on function public.zad_glucose_may_view(uuid, uuid) from public, anon, authenticated;

create or replace function public.zad_glucose_overview(p_owner uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid := coalesce(p_owner, auth.uid());
  v_since timestamptz := now() - interval '62 days';
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if not public.zad_glucose_may_view(v_uid, v_owner) then
    return jsonb_build_object('allowed', false);
  end if;
  return jsonb_build_object(
    'allowed', true,
    'minor', not public.zad_urgent_is_adult(v_owner),
    'settings', (select to_jsonb(s) - 'user_id' from public.zad_glucose_settings s where s.user_id = v_owner),
    'readings', coalesce((select jsonb_agg(to_jsonb(r) - 'user_id' order by r.measured_at desc)
                            from public.zad_glucose_readings r
                           where r.user_id = v_owner and r.measured_at >= v_since), '[]'::jsonb),
    'regimens', coalesce((select jsonb_agg(to_jsonb(g) - 'user_id' order by g.insulin_kind, g.name)
                            from public.zad_insulin_regimens g
                           where g.user_id = v_owner and g.removed_at is null), '[]'::jsonb),
    'doses', coalesce((select jsonb_agg(to_jsonb(d) - 'user_id' order by d.taken_at desc)
                         from public.zad_insulin_doses d where d.user_id = v_owner and d.taken_at >= v_since), '[]'::jsonb),
    'meals', coalesce((select jsonb_agg(to_jsonb(m) - 'user_id' order by m.eaten_at desc)
                         from public.zad_glucose_meals m where m.user_id = v_owner and m.eaten_at >= v_since), '[]'::jsonb),
    'sleep', case when v_uid = v_owner then
               (select case when s.sleep_in_patterns then jsonb_build_object('bed', u.sleep_bed, 'wake', u.sleep_wake) end
                  from public.zad_glucose_settings s join public.zad_users u on u.id = s.user_id where s.user_id = v_owner) end);
end $$;
revoke all on function public.zad_glucose_overview(uuid) from public, anon;
grant execute on function public.zad_glucose_overview(uuid) to authenticated;

-- شاشة المشاركة: مين أقدر أختاره بالاسم، ومين شاركني، وأولادي اللي أنا اللي بفعّل لهم.
create or replace function public.zad_glucose_people()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  return jsonb_build_object(
    'minor', not public.zad_urgent_is_adult(v_uid),
    'can_choose', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', p.user_id, 'name', p.name,
               'shared', v.viewer_id is not null, 'alerts', coalesce(v.alerts, false)) order by p.name, p.user_id)
        from (select distinct on (b.user_id) b.user_id, nullif(btrim(b.alias), '') as name
                from public.family_members a join public.family_members b on b.family_id = a.family_id
               where a.user_id = v_uid and b.user_id <> v_uid and public.zad_urgent_is_adult(b.user_id)
               order by b.user_id, b.created_at) p
        left join public.zad_glucose_viewers v on v.user_id = v_uid and v.viewer_id = p.user_id
       where public.zad_urgent_is_adult(v_uid)), '[]'::jsonb),
    'shared_with_me', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', v.user_id, 'name',
               (select nullif(btrim(m.alias), '') from public.family_members m where m.user_id = v.user_id order by m.created_at limit 1),
               'child', not public.zad_urgent_is_adult(v.user_id)) order by v.created_at, v.user_id)
        from public.zad_glucose_viewers v
        join public.zad_glucose_settings s on s.user_id = v.user_id and s.enabled
       where v.viewer_id = v_uid and public.zad_glucose_may_view(v_uid, v.user_id)), '[]'::jsonb),
    'children', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', c.user_id, 'name', c.name,
               'enabled', coalesce((select s.enabled from public.zad_glucose_settings s where s.user_id = c.user_id), false))
             order by c.name, c.user_id)
        from (select distinct on (b.user_id) b.user_id, nullif(btrim(b.alias), '') as name
                from public.family_members a join public.family_members b on b.family_id = a.family_id
               where a.user_id = v_uid and b.user_id <> v_uid and v_uid = any (public.zad_child_adults(b.user_id))
               order by b.user_id, b.created_at) c), '[]'::jsonb));
end $$;
revoke all on function public.zad_glucose_people() from public, anon;
grant execute on function public.zad_glucose_people() to authenticated;

-- خروج أي طرف من العيلة = مشاركته (كصاحب أو كشايف) بتتمسح، والرجوع محتاج اختيار جديد.
create or replace function public.zad_glucose_member_left()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'UPDATE' and new.family_id is not distinct from old.family_id and new.user_id is not distinct from old.user_id then
    return new;
  end if;
  if old.user_id is not null then
    delete from public.zad_glucose_viewers v
     where (v.user_id = old.user_id or v.viewer_id = old.user_id)
       and not exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                        where a.user_id = v.user_id and b.user_id = v.viewer_id);
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
revoke all on function public.zad_glucose_member_left() from public, anon, authenticated;
drop trigger if exists zad_glucose_member_left on public.family_members;
create trigger zad_glucose_member_left
  after delete or update of family_id, user_id on public.family_members
  for each row execute function public.zad_glucose_member_left();
