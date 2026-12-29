-- 20261234220000: old talk stays, and leaves with its account.
\set ON_ERROR_STOP on
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000c1');
insert into public.zad_chat_turns (user_id, role, text, created_at)
  select '00000000-0000-0000-0000-0000000000c1', 'user', 'رسالة ' || k, now() - make_interval(days => 100 - k) from generate_series(1, 100) k;
select pg_temp.ok((select count(*) from public.zad_chat_turns) = 100, 'a hundred messages are all kept');
delete from auth.users where id = '00000000-0000-0000-0000-0000000000c1';
select pg_temp.ok((select count(*) from public.zad_chat_turns) = 0, 'and go with the account');
\echo keep_every_talk: all checks passed
