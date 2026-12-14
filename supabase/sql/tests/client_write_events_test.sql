-- خطة ٣.١أ: كتابة مباشرة = حدث واحد، الباب = حدث واحد (مش اتنين)، service_role = ولا حدث، والحدث من غير قيم.
\set ON_ERROR_STOP on
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
create or replace function pg_temp.n(p_kind text) returns bigint language sql as $$ select count(*) from public.zad_events where kind = p_kind $$;
grant select on public.zad_events, public.zad_household_members to authenticated;
select zad_self_member('11111111-1111-1111-1111-111111111111');


set role authenticated;
select set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111"}', false);
-- ١) إدخال مباشر: حدث واحد، أسماء أعمدة من غير قيم.
insert into public.zad_shopping_list (user_id, item_name, quantity) values ('11111111-1111-1111-1111-111111111111', 'سر-لبن', 2);
select pg_temp.check(pg_temp.n('shopping.client_upsert') = 1, 'direct insert = one event');
select pg_temp.check((select source from public.zad_events where kind = 'shopping.client_upsert') = 'client_direct', 'source client_direct');
select pg_temp.check((select payload::text from public.zad_events where kind = 'shopping.client_upsert') not like '%سر-لبن%', 'no values in payload');
select pg_temp.check((select payload -> 'columns' from public.zad_events where kind = 'shopping.client_upsert') @> '["item_name"]', 'column names listed');
-- ٢) تعديل: حدث بالعمود اللي اتغير بس؛ تعديل من غير تغيير = ولا حدث.
update public.zad_shopping_list set is_purchased = true;
select pg_temp.check(pg_temp.n('shopping.client_upsert') = 2, 'update = one more event');
select pg_temp.check(exists (select 1 from public.zad_events where kind = 'shopping.client_upsert' and payload -> 'columns' = '["is_purchased"]'::jsonb), 'only changed column');
update public.zad_shopping_list set is_purchased = true;
select pg_temp.check(pg_temp.n('shopping.client_upsert') = 2, 'no-op update = no event');
-- ٣) الباب: صف واحد وحدث واحد (بتاع الباب)، من غير حدث التريجر.
select public.fake_door('11111111-1111-1111-1111-111111111111');
select pg_temp.check(pg_temp.n('shopping.added') = 1 and pg_temp.n('shopping.client_upsert') = 2, 'door write = exactly one event, none from the trigger');
-- ٤) مسح مباشر، وجدول بمفتاح user_id من غير id، وشات بـsender_id نص.
delete from public.zad_shopping_list where item_name = 'door';
select pg_temp.check(pg_temp.n('shopping.client_delete') = 1, 'direct delete = one event');
insert into public.zad_broke_mode values ('11111111-1111-1111-1111-111111111111', null);
select pg_temp.check(pg_temp.n('broke_mode.client_upsert') = 1, 'table without id');
insert into public.chat_messages (sender_id, message) values ('11111111-1111-1111-1111-111111111111', 'رسالة سرية');
select pg_temp.check(pg_temp.n('family_chat.client_upsert') = 1, 'chat event');
select pg_temp.check((select string_agg(payload::text, '') from public.zad_events) not like '%رسالة سرية%', 'chat text never in an event');
-- ٥) العميل مايزوّرش حدث بنداء الدالة.
do $$ begin
  perform public.zad_client_write_event('x', 'upsert', 't', null, null);
  perform pg_temp.check(pg_temp.n('x.client_upsert') = 0, 'direct call writes nothing');
end $$;
reset role;
-- ٦) service_role: ولا حدث من التريجر.
set role service_role;
insert into public.zad_shopping_list (user_id, item_name, quantity) values ('11111111-1111-1111-1111-111111111111', 'svc', 1);
reset role;
select pg_temp.check(pg_temp.n('shopping.client_upsert') = 2, 'service_role write = no trigger event');
select 'client_write_events: all checks passed';
