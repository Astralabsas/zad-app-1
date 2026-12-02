-- E13 (20261202140000): «الطلب وصل واتدفع» = purchase.received، manual بس، بيعدّي على money.purchase، وبيتعاد من غير تكرار.
-- بعد: سلسلة household_privacy_learned + purchase_received_scaffold + المايجريشن.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('bbbbbbbb-0000-0000-0000-00000000000a');
insert into public.zad_users (id, name) values ('bbbbbbbb-0000-0000-0000-00000000000a', 'أ');
select public.zad_self_member('bbbbbbbb-0000-0000-0000-00000000000a');

select set_config('request.jwt.claims', '{"role":"service_role"}', false);

create function pg_temp.recv(p_cid text, p_source text, p_purchase jsonb)
returns jsonb language sql as $$
  select public.zad_commit_intent(jsonb_build_object('user_id', 'bbbbbbbb-0000-0000-0000-00000000000a', 'kind', 'purchase.received',
    'client_event_id', p_cid, 'source', p_source, 'payload', jsonb_build_object('purchase', p_purchase)));
$$;

-- ١) مصادر الفلوس الصامتة مرفوضة، ومفيش مصروف، ومتسجّلة في الحراس
select pg_temp.check(pg_temp.recv('r:m', 'model', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120,"title":"طلب"}') ->> 'reason' = 'manual_only', 'model refused');
select pg_temp.check(pg_temp.recv('r:c', 'cron', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120,"title":"طلب"}') ->> 'reason' = 'manual_only', 'cron refused');
select pg_temp.check(pg_temp.recv('r:b', 'bank', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120,"title":"طلب"}') ->> 'reason' = 'manual_only', 'bank refused');
select pg_temp.check(pg_temp.recv('r:r', 'receipt', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120,"title":"طلب"}') ->> 'reason' = 'manual_only', 'receipt refused');
select pg_temp.check((select count(*) = 0 from public.zad_transactions), 'refusals wrote no money');
select pg_temp.check((select count(*) = 4 from public.zad_guard_events where kind = 'purchase.received' and reason = 'manual_only'), 'refusals logged');
select pg_temp.check((select count(*) = 0 from public.zad_events where kind = 'purchase.received'), 'no event for refusals');

-- ٢) الشكل
select pg_temp.check(pg_temp.recv('r:n', 'manual', '{"amount":120,"title":"طلب"}') ->> 'reason' = 'purchase_id_required', 'id required');
select pg_temp.check(pg_temp.recv('r:n2', 'manual', '{"id":"not-a-uuid","amount":120}') ->> 'reason' = 'purchase_id_required', 'bad id refused');
select pg_temp.check(public.zad_commit_intent(jsonb_build_object('user_id', 'bbbbbbbb-0000-0000-0000-00000000000a', 'kind', 'purchase.received',
  'client_event_id', 'r:p', 'source', 'manual', 'payload', '{}'::jsonb)) ->> 'reason' = 'bad_payload', 'purchase object required');
select pg_temp.check(pg_temp.recv('r:z', 'manual', '{"id":"cccccccc-0000-0000-0000-000000000002","amount":0}') ->> 'reason' = 'amount_invalid', 'money refusal passes through');

-- ٣) manual: بيتسجّل من money.purchase، والحدث في الدفتر
select pg_temp.check((pg_temp.recv('purchase.received:cccccccc-0000-0000-0000-000000000001', 'manual', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120,"title":"طلب"}') ->> 'ok')::boolean, 'manual accepted');
select pg_temp.check((select count(*) = 1 and max(amount) = 120 from public.zad_transactions), 'one expense');
select pg_temp.check((select id = 'cccccccc-0000-0000-0000-000000000001' from public.zad_transactions), 'purchase id is the expense id');
select pg_temp.check((select count(*) = 1 and bool_and(source = 'manual') from public.zad_events where kind = 'purchase.received'), 'event on the ledger as manual');
select pg_temp.check((select (payload ->> 'received')::boolean from public.zad_events where kind = 'purchase.received'), 'received flag in the event');

-- ٤) إعادة بنفس المفتاح = duplicate، وبمفتاح تاني ونفس id = نفس الصف (من غير مصروف تاني)
select pg_temp.check((pg_temp.recv('purchase.received:cccccccc-0000-0000-0000-000000000001', 'manual', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120}') ->> 'duplicate')::boolean, 'same key is duplicate');
select pg_temp.check((pg_temp.recv('r:again', 'manual', '{"id":"cccccccc-0000-0000-0000-000000000001","amount":120,"title":"طلب"}') ->> 'ok')::boolean, 'other key same id ok');
select pg_temp.check((select count(*) = 1 from public.zad_transactions), 'no second expense');

-- ٥) money.purchase القديم لسه شغال زي ما هو (مش بيعدّي من هنا)، وpurchase.rated لسه شغال
select pg_temp.check((public.zad_commit_intent(jsonb_build_object('user_id', 'bbbbbbbb-0000-0000-0000-00000000000a', 'kind', 'purchase.rated',
  'client_event_id', 'r:rate', 'source', 'model', 'payload', jsonb_build_object('item_name', 'رز', 'rating', 'necessary'))) ->> 'ok')::boolean, 'rated still works from any source');

-- ٦) غلاف الموبايل: بيقبل النوع الجديد دايماً manual
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"bbbbbbbb-0000-0000-0000-00000000000a"}', false);
set role authenticated;
select pg_temp.check((public.zad_commit_my_intent('purchase.received', 'purchase.received:cccccccc-0000-0000-0000-000000000003',
  '{"purchase":{"id":"cccccccc-0000-0000-0000-000000000003","amount":55,"title":"طلب تاني"}}') ->> 'ok')::boolean, 'mobile wrapper accepts it');
reset role;
select pg_temp.check((select source = 'manual' from public.zad_events where client_event_id = 'purchase.received:cccccccc-0000-0000-0000-000000000003'), 'wrapper source is manual');
select pg_temp.check((select count(*) = 2 from public.zad_transactions), 'second expense via wrapper');

select 'purchase_received_test ok';
