-- 20261204180000: one row per (user, key), two keys only, server only, gone with the account.
\set ON_ERROR_STOP on
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000c001');
set role service_role;
insert into public.zad_cold_start_asks (user_id, key, channel) values ('00000000-0000-0000-0000-00000000c001', 'income_source', 'chat');
insert into public.zad_cold_start_asks (user_id, key, channel) values ('00000000-0000-0000-0000-00000000c001', 'pay_day', 'moment');
do $$ begin
  begin
    insert into public.zad_cold_start_asks (user_id, key, channel) values ('00000000-0000-0000-0000-00000000c001', 'pay_day', 'chat');
    raise exception 'the same key must not be claimed twice';
  exception when unique_violation then null; end;
  begin
    insert into public.zad_cold_start_asks (user_id, key, channel) values ('00000000-0000-0000-0000-00000000c001', 'gender', 'chat');
    raise exception 'a third key must be refused';
  exception when check_violation then null; end;
end $$;
reset role;
set role authenticated;
do $$ begin
  begin perform 1 from public.zad_cold_start_asks; raise exception 'authenticated read must be refused';
  exception when insufficient_privilege then null; end;
  begin delete from public.zad_cold_start_asks; raise exception 'authenticated delete must be refused';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$ begin
  if not (select relrowsecurity from pg_class where oid = 'public.zad_cold_start_asks'::regclass) then
    raise exception 'RLS must be on';
  end if;
  delete from auth.users where id = '00000000-0000-0000-0000-00000000c001';
  if exists (select 1 from public.zad_cold_start_asks) then raise exception 'rows must cascade with the account'; end if;
end $$;
\echo ALL OK
