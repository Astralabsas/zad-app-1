-- E28-11 (20261202170000): غلاف الموبايل يقبل purchase.rated، وpurchase.received لسه شغال بعد النسخة الجديدة.
-- بعد: سلسلة household_privacy_learned + purchase_received_scaffold + 140000 + 170000.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('bbbbbbbb-0000-0000-0000-00000000000b');
insert into public.zad_users (id, name) values ('bbbbbbbb-0000-0000-0000-00000000000b', 'ب');
select public.zad_self_member('bbbbbbbb-0000-0000-0000-00000000000b');

select set_config('request.jwt.claims', '{"role":"authenticated","sub":"bbbbbbbb-0000-0000-0000-00000000000b"}', false);
select pg_temp.check((public.zad_commit_my_intent('purchase.rated', 'rate:wrapper:1',
  '{"item_name":"رز","rating":"necessary"}') ->> 'ok')::boolean, 'mobile wrapper accepts purchase.rated');
select pg_temp.check((public.zad_commit_my_intent('purchase.rated', 'rate:wrapper:2',
  '{"item_name":"رز","rating":"not_a_rating"}') ->> 'ok')::boolean is not true, 'a bad rating is still refused');
select pg_temp.check((public.zad_commit_my_intent('purchase.received', 'purchase.received:cccccccc-0000-0000-0000-0000000000b1',
  '{"purchase":{"id":"cccccccc-0000-0000-0000-0000-0000000000b1","amount":20,"title":"طلب"}}') ->> 'ok')::boolean, 'purchase.received survives the reissue');
select pg_temp.check((public.zad_commit_my_intent('not.a.kind', 'x:1', '{}') ->> 'ok')::boolean is not true, 'unknown kinds are still refused');

select 'wrapper_purchase_rated_test ok';
