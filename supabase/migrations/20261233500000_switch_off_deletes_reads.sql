-- Privacy rule "stop deletes derived data": turning a notification-reading switch off
-- (or deleting its row) deletes the structured reads already extracted for that kind.
-- Appointments the user already made from those reads are their own data and stay.
create or replace function public.zad_switch_off_deletes_reads()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if old.enabled then
      delete from public.zad_notification_reads where user_id = old.user_id and kind = old.kind;
    end if;
    return old;
  end if;
  if old.enabled and not new.enabled then
    delete from public.zad_notification_reads where user_id = new.user_id and kind = new.kind;
  end if;
  return new;
end $$;
revoke execute on function public.zad_switch_off_deletes_reads() from public, anon, authenticated;

drop trigger if exists zad_switch_off_deletes_reads_upd on public.zad_notification_switches;
create trigger zad_switch_off_deletes_reads_upd after update of enabled on public.zad_notification_switches
  for each row execute function public.zad_switch_off_deletes_reads();
drop trigger if exists zad_switch_off_deletes_reads_del on public.zad_notification_switches;
create trigger zad_switch_off_deletes_reads_del after delete on public.zad_notification_switches
  for each row execute function public.zad_switch_off_deletes_reads();
