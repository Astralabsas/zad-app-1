-- Plan 1.1 (risk R2): a child cannot remove themself from their family.
-- Before this, the family_members_delete policy let any member delete their own
-- row, so a child could leave alone and every minor restriction that depends on
-- the membership (zad_is_minor_user) lifted with it.
-- A family admin (the guardian) can still remove a child. Account purge runs
-- without a caller (auth.uid() is null) and is not affected.
--
-- Tested on production inside a transaction that was rolled back (2026-12-13):
-- the Saudi test child got minor_cannot_leave, and the family admin removed the
-- same row (1 row).
--
-- Rollback:
--   drop trigger if exists zad_family_members_guard_minor_leave on public.family_members;
--   drop function if exists public.zad_family_members_guard_minor_leave();

create or replace function public.zad_family_members_guard_minor_leave()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if old.user_id = (select auth.uid())
     and public.zad_is_minor_user(old.user_id)
     and not public.zad_is_family_admin(old.family_id) then
    raise exception 'minor_cannot_leave'
      using errcode = 'P0001', hint = 'A guardian can remove a child from the family.';
  end if;
  return old;
end $$;

revoke all on function public.zad_family_members_guard_minor_leave() from public, anon, authenticated;

drop trigger if exists zad_family_members_guard_minor_leave on public.family_members;
create trigger zad_family_members_guard_minor_leave
  before delete on public.family_members
  for each row execute function public.zad_family_members_guard_minor_leave();
