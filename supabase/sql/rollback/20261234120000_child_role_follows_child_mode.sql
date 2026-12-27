-- Puts back the trigger function of 20261233280000. Not a migration until it is needed.
-- Members the switch had made 'child' keep that role: they are children by the flag either way, and the parent's switch
-- turned off gives 'member' back.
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
  return new;
end $$;
revoke all on function public.zad_family_members_guard_child_mode() from public, anon, authenticated;
