-- 9.2: موافقة مسؤولين اتنين على الصرف الكبير. P وM مسؤولين، وC طفل رصيده ١٠٠.
\set ON_ERROR_STOP on
\set QUIET 1
insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000c1'), ('00000000-0000-0000-0000-0000000000b1') on conflict do nothing;
create or replace function pg_temp.who(p text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', case p
    when 'P' then '00000000-0000-0000-0000-0000000000a1' when 'M' then '00000000-0000-0000-0000-0000000000b1' when 'C' then '00000000-0000-0000-0000-0000000000c1' end,
    'role', 'authenticated')::text, false);
end $$;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
grant execute on function pg_temp.who(text) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
create table if not exists ctx (k text primary key, v text);
grant all on ctx to authenticated;
create or replace function ctxv(k text) returns uuid language sql as $$ select v::uuid from ctx where ctx.k = $1 $$;
grant execute on function ctxv(text) to authenticated;
\set QUIET 0

-- Setup through the real functions: P makes the family, C joins as a child with 100 to spend.
select pg_temp.who('P'); set role authenticated;
insert into ctx select 'fam', (zad_create_family('بابا')->>'family_id');
insert into ctx select 'code', (select invite_code from family_groups);
reset role; select pg_temp.who('C'); set role authenticated;
select zad_join_family((select v from ctx where k = 'code'), 'يوسف');
reset role;
insert into ctx select 'C', id from family_members where user_id = '00000000-0000-0000-0000-0000000000c1';
select pg_temp.who('P'); set role authenticated;
update family_members set role = 'child' where id = ctxv('C');
select zad_send_allowance(ctxv('C'), 100);
reset role;

create or replace function pg_temp.ask(p_amount int, p_kind text) returns uuid language plpgsql as $$
declare v uuid; v_me text := current_setting('request.jwt.claims', true);
begin
  perform pg_temp.who('C');  -- a request is only ever in the asker's own name
  insert into chat_messages (family_id, sender_id, message, message_type, metadata)
  values (ctxv('fam'), ctxv('C')::text, 'عايز ' || p_amount, 'PURCHASE_REQUEST',
          json_build_object('amount', p_amount, 'status', 'PENDING', 'kind', p_kind)::text)
  returning id into v;
  perform set_config('request.jwt.claims', v_me, false);
  return v;
end $$;

-- مسؤول واحد: القاعدة ماتتفتحش.
select pg_temp.who('P');
select pg_temp.check(zad_set_two_ok_above(50) ->> 'reason' = 'need_two_admins', 'one admin cannot turn it on');
insert into family_members (family_id, user_id, role, alias) values (ctxv('fam'), '00000000-0000-0000-0000-0000000000b1', 'admin', 'ماما');
select pg_temp.who('C');
select pg_temp.check(zad_set_two_ok_above(50) ->> 'reason' = 'not_an_admin', 'a child cannot set it');
select pg_temp.who('P');
select pg_temp.check(zad_set_two_ok_above(-1) ->> 'reason' = 'invalid_input', 'negative refused');
select pg_temp.check((zad_set_two_ok_above(50) ->> 'ok')::boolean, 'set to 50');
select pg_temp.check((select count(*) = 1 from app_notifications where user_id = '00000000-0000-0000-0000-0000000000b1' and title = 'قاعدة الصرف اتغيّرت'), 'the other admin is told');

insert into ctx select 'big', pg_temp.ask(50, 'purchase');
insert into ctx select 'small', pg_temp.ask(49, 'purchase');
select pg_temp.check(zad_decide_purchase_request(ctxv('small'), true) ->> 'status' = 'APPROVED', 'under the line: one is enough');
select pg_temp.check((select balance = 51 from family_members where id = ctxv('C')), 'small one debited');
select pg_temp.check(zad_decide_purchase_request(ctxv('big'), true) ->> 'reason' = 'needs_second_approval', 'at the line: waits');
select pg_temp.check(zad_decide_purchase_request(ctxv('big'), true) ->> 'reason' = 'needs_second_approval', 'the same admin twice is still one');
select pg_temp.check((select balance = 51 from family_members where id = ctxv('C')), 'nothing debited yet');
select pg_temp.who('M');
select pg_temp.check(zad_decide_purchase_request(ctxv('big'), true) ->> 'status' = 'APPROVED', 'the second admin completes it');
select pg_temp.check((select balance = 1 from family_members where id = ctxv('C')), 'debited once');

-- الرفض من واحد يكفي، واللي وافق وبعدين مابقاش مسؤول صوته مايتحسبش.
insert into ctx select 'r', pg_temp.ask(60, 'allowance');
select pg_temp.check(zad_decide_purchase_request(ctxv('r'), false) ->> 'status' = 'REJECTED', 'one refusal is enough');
insert into ctx select 'gone', pg_temp.ask(60, 'allowance');
select pg_temp.check(zad_decide_purchase_request(ctxv('gone'), true) ->> 'reason' = 'needs_second_approval', 'allowances count too');
insert into auth.users values ('00000000-0000-0000-0000-0000000000d1') on conflict do nothing;
insert into family_members (family_id, user_id, role) values (ctxv('fam'), '00000000-0000-0000-0000-0000000000d1', 'admin');
update family_members set role = 'member' where user_id = '00000000-0000-0000-0000-0000000000b1';
select pg_temp.who('P');
select pg_temp.check(zad_decide_purchase_request(ctxv('gone'), true) ->> 'reason' = 'needs_second_approval', 'a former admin does not count');
delete from family_members where user_id = '00000000-0000-0000-0000-0000000000d1';
select pg_temp.check(zad_decide_purchase_request(ctxv('gone'), true) ->> 'status' = 'APPROVED', 'one admin left: not stuck forever');
select pg_temp.check(not has_table_privilege('authenticated', 'public.zad_purchase_approvals', 'select,insert,update,delete'), 'approvals are closed to clients');
