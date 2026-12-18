-- 5.5: Value-first invite before full signup (`zad_household_staff` + `zad_trips`).
-- Rollback: drop response_status/responded_at on zad_trips, drop zad_invite_card_preview/respond,
-- and restore zad_trip_add's v_user is null guard from 20261232140000_household_staff_trips.sql.
--
-- Privacy rule:
--   Unauthenticated preview/response is exposed ONLY through service_role RPCs
--   (`zad_invite_card_preview` and `zad_invite_card_respond`, called by the
--   rate-limited `zad-invite-card` Edge Function).
--   Preview returns ONLY: inviter alias, staff role/label, invite expiry, and
--   pending trip logistics (id, title, place, at, status, response_status).
--   Zero family_id, user_id, money, health, or PII.

alter table public.zad_trips
  add column if not exists response_status text not null default 'pending';

alter table public.zad_trips
  drop constraint if exists zad_trips_response_status_check;

alter table public.zad_trips
  add constraint zad_trips_response_status_check
  check (response_status in ('pending', 'approved', 'declined'));

alter table public.zad_trips
  add column if not exists responded_at timestamptz;

-- Allow admins to attach pending trips to unclaimed, non-expired invited staff rows
-- so the invitee sees real value on the invite card before full signup.
create or replace function public.zad_trip_add(
  p_staff uuid,
  p_title text,
  p_place text default null,
  p_at timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_family uuid;
  v_id uuid;
  v_user uuid;
  v_code text;
  v_expires timestamptz;
begin
  select family_id, user_id, claim_code, claim_expires_at
    into v_family, v_user, v_code, v_expires
    from public.zad_household_staff
   where id = p_staff;

  if v_family is null or auth.uid() is null or not public.zad_is_family_admin(v_family) then
    return jsonb_build_object('ok', false, 'reason', 'not_admin');
  end if;

  if v_user is null and (v_code is null or v_expires is null or v_expires <= now()) then
    return jsonb_build_object('ok', false, 'reason', 'staff_not_claimed');
  end if;

  if length(btrim(coalesce(p_title, ''))) not between 1 and 120 then
    return jsonb_build_object('ok', false, 'reason', 'title_invalid');
  end if;

  insert into public.zad_trips (family_id, staff_id, title, place, at)
  values (v_family, p_staff, btrim(p_title), nullif(left(btrim(coalesce(p_place, '')), 200), ''), p_at)
  returning id into v_id;

  return jsonb_build_object('ok', true, 'trip_id', v_id);
end $$;

-- Service-role-only preview of an unclaimed staff invite code.
-- Returns ONLY safe card preview fields: inviter alias, staff role, and pending trip(s).
create or replace function public.zad_invite_card_preview(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(btrim(coalesce(p_code, '')));
  v_staff public.zad_household_staff%rowtype;
  v_inviter_alias text;
  v_trips jsonb;
begin
  if v_code = '' then
    return jsonb_build_object('ok', false, 'reason', 'bad_code');
  end if;

  select *
    into v_staff
    from public.zad_household_staff
   where claim_code = v_code
     and user_id is null
     and claim_expires_at > now();

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'bad_code');
  end if;

  select coalesce(
    nullif(nullif(btrim(m.alias), ''), 'رب الأسرة'),
    nullif(btrim(u.name), ''),
    nullif(btrim(m.alias), '')
  )
    into v_inviter_alias
    from public.family_members m
    left join public.zad_users u on u.id = m.user_id
   where m.family_id = v_staff.family_id
     and m.role = 'admin'
   order by m.created_at asc
   limit 1;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', t.id,
        'title', t.title,
        'place', t.place,
        'at', t.at,
        'status', t.status,
        'response_status', t.response_status
      )
      order by t.at asc nulls first, t.created_at asc
    ),
    '[]'::jsonb
  )
    into v_trips
    from (
      select id, title, place, at, status, response_status, created_at
        from public.zad_trips
       where staff_id = v_staff.id
         and status = 'pending'
       order by at asc nulls first, created_at asc
       limit 10
    ) t;

  return jsonb_build_object(
    'ok', true,
    'inviter_alias', v_inviter_alias,
    'staff_role', v_staff.kind,
    'staff_label', v_staff.label,
    'expires_at', v_staff.claim_expires_at,
    'trip', coalesce(v_trips->0, 'null'::jsonb),
    'trips', v_trips
  );
end $$;

-- Service-role-only approve/decline action for a pending trip on an unclaimed invite card.
create or replace function public.zad_invite_card_respond(
  p_code text,
  p_trip_id uuid,
  p_action text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(btrim(coalesce(p_code, '')));
  v_action text := lower(btrim(coalesce(p_action, '')));
  v_staff public.zad_household_staff%rowtype;
  v_trip public.zad_trips%rowtype;
begin
  if v_action not in ('approve', 'decline') then
    return jsonb_build_object('ok', false, 'reason', 'bad_action');
  end if;

  if v_code = '' then
    return jsonb_build_object('ok', false, 'reason', 'bad_code');
  end if;

  if p_trip_id is null then
    return jsonb_build_object('ok', false, 'reason', 'trip_not_found');
  end if;

  select *
    into v_staff
    from public.zad_household_staff
   where claim_code = v_code
     and user_id is null
     and claim_expires_at > now();

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'bad_code');
  end if;

  select *
    into v_trip
    from public.zad_trips
   where id = p_trip_id
     and staff_id = v_staff.id
     for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'trip_not_found');
  end if;

  if v_action = 'approve' then
    if v_trip.status = 'cancelled' then
      return jsonb_build_object('ok', false, 'reason', 'trip_cancelled');
    end if;

    update public.zad_trips
       set response_status = 'approved',
           responded_at = now()
     where id = v_trip.id;

    return jsonb_build_object(
      'ok', true,
      'trip_id', v_trip.id,
      'action', 'approve',
      'status', v_trip.status,
      'response_status', 'approved'
    );
  end if;

  update public.zad_trips
     set response_status = 'declined',
         status = 'cancelled',
         responded_at = now()
   where id = v_trip.id;

  return jsonb_build_object(
    'ok', true,
    'trip_id', v_trip.id,
    'action', 'decline',
    'status', 'cancelled',
    'response_status', 'declined'
  );
end $$;

revoke all on function public.zad_invite_card_preview(text), public.zad_invite_card_respond(text, uuid, text)
  from public, anon, authenticated;
grant execute on function public.zad_invite_card_preview(text), public.zad_invite_card_respond(text, uuid, text)
  to service_role;
