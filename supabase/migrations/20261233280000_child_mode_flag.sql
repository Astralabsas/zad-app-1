-- M1.10: Child Mode is an explicit flag on the member, not a guess from the role name.
-- Backfilled from today's rule so nothing changes on day one. Turning it ON for someone who is
-- unknown-age or an adult needs that person themself (consent); only a family admin flips it.

alter table public.family_members add column if not exists child_mode boolean not null default false;

update public.family_members set child_mode = true
 where not child_mode and (role = 'child' or member_kind in ('child', 'teen')
   or (birth_year is not null and extract(year from now())::int - birth_year < 18));

-- The flag is written only through zad_set_child_mode (it sets zad.child_mode_rpc for its own
-- transaction). A role set to 'child' elsewhere still switches the mode on, as before.
create or replace function public.zad_family_members_guard_child_mode()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'INSERT' then
    new.child_mode := coalesce(new.role = 'child' or new.member_kind in ('child', 'teen')
      or extract(year from now())::int - new.birth_year < 18, false);
    return new;
  end if;
  if new.child_mode is distinct from old.child_mode and auth.uid() is not null
     and coalesce(current_setting('zad.child_mode_rpc', true), '') <> '1' then
    raise exception 'child_mode_via_rpc_only' using errcode = '42501';
  end if;
  if new.role = 'child' and old.role is distinct from 'child' then new.child_mode := true; end if;
  return new;
end $$;
revoke all on function public.zad_family_members_guard_child_mode() from public, anon, authenticated;

drop trigger if exists family_members_guard_child_mode on public.family_members;
create trigger family_members_guard_child_mode
  before insert or update on public.family_members
  for each row execute function public.zad_family_members_guard_child_mode();

create or replace function public.zad_set_child_mode(p_member uuid, p_on boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  m public.family_members%rowtype;
  v_minor boolean;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select * into m from public.family_members where id = p_member;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if not public.zad_is_family_admin(m.family_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_an_admin');
  end if;
  v_minor := m.birth_year is not null and extract(year from now())::int - m.birth_year < 18;
  if p_on and not v_minor and m.user_id is distinct from v_me then
    return jsonb_build_object('ok', false, 'reason', 'needs_consent');
  end if;
  perform set_config('zad.child_mode_rpc', '1', true);
  -- Off also drops the role 'child', or the old role-name rule would keep the member a child.
  update public.family_members
     set child_mode = p_on, role = case when not p_on and role = 'child' then 'member' else role end
   where id = p_member;
  perform set_config('zad.child_mode_rpc', '', true);
  return jsonb_build_object('ok', true, 'child_mode', p_on);
end $$;
revoke all on function public.zad_set_child_mode(uuid, boolean) from public, anon;
grant execute on function public.zad_set_child_mode(uuid, boolean) to authenticated;

-- The explicit flag now decides minor-ness for family members; household kids stay as they were.
create or replace function public.zad_is_minor_user(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null and (
    exists (select 1 from public.family_members where user_id = p_who and child_mode)
    or exists (select 1 from public.zad_household_members
                where linked_user_id = p_who and kind = 'child' and archived_at is null));
$$;
revoke all on function public.zad_is_minor_user(uuid) from public, anon, authenticated;
grant execute on function public.zad_is_minor_user(uuid) to service_role;
