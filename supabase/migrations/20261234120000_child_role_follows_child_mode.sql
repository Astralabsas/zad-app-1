-- Child Mode and the role 'child' say the same thing. The parent's switch set only child_mode, while about 40 functions here,
-- the edge functions and the published app decide by the role: a son who joined as an ordinary member read his mother's
-- shared notes, and his father could not see his schedule.
-- Rule: the flag decides (as in zad_is_minor_user), and an ordinary member's role follows it in the trigger that already
-- guards the flag. An admin keeps the role admin (a family is never left without one); zad_is_minor_user still covers them.
-- The switch turned off gives the role 'member' back, as before.
-- Way back: supabase/sql/rollback/20261234120000_child_role_follows_child_mode.sql

create or replace function public.zad_family_members_guard_child_mode()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'INSERT' then
    new.child_mode := coalesce(new.role = 'child', false);
    return new;
  end if;
  if new.child_mode is distinct from old.child_mode and auth.uid() is not null
     and coalesce(current_setting('zad.child_mode_rpc', true), '') <> '1' then
    raise exception 'child_mode_via_rpc_only' using errcode = '42501';
  end if;
  if new.role = 'child' and old.role is distinct from 'child' then new.child_mode := true; end if;
  if new.child_mode and coalesce(new.role, 'member') = 'member' then new.role := 'child'; end if;
  return new;
end $$;
revoke all on function public.zad_family_members_guard_child_mode() from public, anon, authenticated;

update public.family_members set role = 'child' where child_mode and coalesce(role, 'member') = 'member';
