\set ON_ERROR_STOP on
insert into public.zad_appointments (user_id, title, source, external_ref)
  values ('00000000-0000-0000-0000-000000000001', 'x1', 'calendar', '1:100');
do $$ begin
  -- same ref, same user: refused
  begin
    insert into public.zad_appointments (user_id, title, source, external_ref)
      values ('00000000-0000-0000-0000-000000000001', 'x2', 'calendar', '1:100');
    raise exception 'duplicate ref accepted';
  exception when unique_violation then null; end;
  -- same ref, other user: fine; null refs never clash
  insert into public.zad_appointments (user_id, title, source, external_ref)
    values ('00000000-0000-0000-0000-000000000002', 'x3', 'calendar', '1:100');
  insert into public.zad_appointments (user_id, title) values ('00000000-0000-0000-0000-000000000001', 'a1');
  insert into public.zad_appointments (user_id, title) values ('00000000-0000-0000-0000-000000000001', 'a2');
  -- ref longer than 200 refused
  begin
    insert into public.zad_appointments (user_id, title, source, external_ref)
      values ('00000000-0000-0000-0000-000000000001', 'x4', 'calendar', repeat('a', 201));
    raise exception 'long ref accepted';
  exception when check_violation then null; end;
end $$;
