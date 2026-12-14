-- 2.6: household staff (a driver) and his trips. Rollback: revert (drop the two tables and the five functions).
--
-- Privacy rule: staff are NOT family_members. Every household policy keys on get_my_family_ids() or on family_members,
-- so a staff row there would widen money, health, memory and chat for him. He has his own table and sees only:
--   zad_household_staff  the row that is his (admins of the family see all rows of their family)
--   zad_trips            the trips assigned to him (admins of the family see and manage all of theirs)
-- Reads: RLS select only. Writes: the functions below only (no insert/update/delete grant), each checks auth.uid().
-- Not in the events ledger on purpose: membership-style data, written through the server like zad_create_family.
-- Assets (cars, keys): follow-up, no table here.

create table if not exists public.zad_household_staff (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  kind text not null default 'driver' check (kind in ('driver', 'maid', 'other')),
  label text check (label is null or length(label) <= 60),
  claim_code text unique,
  claim_expires_at timestamptz,
  created_at timestamptz not null default now()
);
create unique index if not exists zad_household_staff_family_user
  on public.zad_household_staff (family_id, user_id) where user_id is not null;

create table if not exists public.zad_trips (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  staff_id uuid not null references public.zad_household_staff(id) on delete cascade,
  title text not null check (length(btrim(title)) between 1 and 120),
  place text check (place is null or length(place) <= 200),
  at timestamptz,
  status text not null default 'pending' check (status in ('pending', 'done', 'cancelled')),
  created_at timestamptz not null default now()
);
create index if not exists zad_trips_staff on public.zad_trips (staff_id, at);

alter table public.zad_household_staff enable row level security;
alter table public.zad_trips enable row level security;
revoke all on public.zad_household_staff, public.zad_trips from public, anon, authenticated;
grant select on public.zad_household_staff, public.zad_trips to authenticated;
grant all on public.zad_household_staff, public.zad_trips to service_role;

drop policy if exists zad_household_staff_read on public.zad_household_staff;
create policy zad_household_staff_read on public.zad_household_staff for select to authenticated
  using (user_id = auth.uid() or public.zad_is_family_admin(family_id));

drop policy if exists zad_trips_read on public.zad_trips;
create policy zad_trips_read on public.zad_trips for select to authenticated
  using (
    public.zad_is_family_admin(family_id)
    or exists (select 1 from public.zad_household_staff s where s.id = staff_id and s.user_id = auth.uid())
  );

-- Admin: a one-time code for a new staff member (7 days). Returns the code.
create or replace function public.zad_staff_invite(p_family uuid, p_kind text default 'driver', p_label text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_code text := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12)); v_id uuid;
begin
  if auth.uid() is null or not public.zad_is_family_admin(p_family) then
    return jsonb_build_object('ok', false, 'reason', 'not_admin');
  end if;
  if p_kind not in ('driver', 'maid', 'other') then
    return jsonb_build_object('ok', false, 'reason', 'bad_kind');
  end if;
  insert into public.zad_household_staff (family_id, kind, label, claim_code, claim_expires_at)
  values (p_family, p_kind, nullif(btrim(p_label), ''), v_code, now() + interval '7 days')
  returning id into v_id;
  return jsonb_build_object('ok', true, 'staff_id', v_id, 'code', v_code);
end $$;

-- The staff member: redeem the code. Once, and never for someone who is already a member of that household.
create or replace function public.zad_staff_claim(p_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_row public.zad_household_staff%rowtype;
begin
  if auth.uid() is null then return jsonb_build_object('ok', false, 'reason', 'not_signed_in'); end if;
  select * into v_row from public.zad_household_staff
   where claim_code = upper(btrim(coalesce(p_code, ''))) and user_id is null and claim_expires_at > now() for update;
  if not found then return jsonb_build_object('ok', false, 'reason', 'bad_code'); end if;
  if exists (select 1 from public.family_members where family_id = v_row.family_id and user_id = auth.uid()) then
    return jsonb_build_object('ok', false, 'reason', 'already_member');
  end if;
  if exists (select 1 from public.zad_household_staff where family_id = v_row.family_id and user_id = auth.uid()) then
    return jsonb_build_object('ok', false, 'reason', 'already_staff');
  end if;
  update public.zad_household_staff set user_id = auth.uid(), claim_code = null, claim_expires_at = null
   where id = v_row.id;
  return jsonb_build_object('ok', true, 'staff_id', v_row.id, 'family_id', v_row.family_id);
end $$;

create or replace function public.zad_staff_remove(p_staff uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_family uuid;
begin
  select family_id into v_family from public.zad_household_staff where id = p_staff;
  if v_family is null or auth.uid() is null or not public.zad_is_family_admin(v_family) then
    return jsonb_build_object('ok', false, 'reason', 'not_admin');
  end if;
  delete from public.zad_household_staff where id = p_staff; -- his trips go with him (cascade)
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.zad_trip_add(p_staff uuid, p_title text, p_place text default null, p_at timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_family uuid; v_id uuid; v_user uuid;
begin
  select family_id, user_id into v_family, v_user from public.zad_household_staff where id = p_staff;
  if v_family is null or auth.uid() is null or not public.zad_is_family_admin(v_family) then
    return jsonb_build_object('ok', false, 'reason', 'not_admin');
  end if;
  if v_user is null then return jsonb_build_object('ok', false, 'reason', 'staff_not_claimed'); end if;
  if length(btrim(coalesce(p_title, ''))) not between 1 and 120 then
    return jsonb_build_object('ok', false, 'reason', 'title_invalid');
  end if;
  insert into public.zad_trips (family_id, staff_id, title, place, at)
  values (v_family, p_staff, btrim(p_title), nullif(left(btrim(coalesce(p_place, '')), 200), ''), p_at)
  returning id into v_id;
  return jsonb_build_object('ok', true, 'trip_id', v_id);
end $$;

-- Admin: any status. The assigned staff member: pending or done on his own trips only.
create or replace function public.zad_trip_set_status(p_trip uuid, p_status text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_t public.zad_trips%rowtype; v_admin boolean; v_mine boolean;
begin
  select * into v_t from public.zad_trips where id = p_trip;
  if not found or auth.uid() is null then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if p_status not in ('pending', 'done', 'cancelled') then
    return jsonb_build_object('ok', false, 'reason', 'bad_status');
  end if;
  v_admin := public.zad_is_family_admin(v_t.family_id);
  v_mine := exists (select 1 from public.zad_household_staff where id = v_t.staff_id and user_id = auth.uid());
  if not (v_admin or (v_mine and p_status in ('pending', 'done'))) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  update public.zad_trips set status = p_status where id = p_trip;
  return jsonb_build_object('ok', true);
end $$;

revoke all on function public.zad_staff_invite(uuid, text, text), public.zad_staff_claim(text), public.zad_staff_remove(uuid),
  public.zad_trip_add(uuid, text, text, timestamptz), public.zad_trip_set_status(uuid, text) from public, anon;
grant execute on function public.zad_staff_invite(uuid, text, text), public.zad_staff_claim(text), public.zad_staff_remove(uuid),
  public.zad_trip_add(uuid, text, text, timestamptz), public.zad_trip_set_status(uuid, text) to authenticated, service_role;
