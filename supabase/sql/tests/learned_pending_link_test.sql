-- E28 integration (20261202150000): نفس الفلوس مابتتكتبش مرتين: بطاقة الاقتراح والمعلّق المربوط بيها، بالترتيبين.
-- بعد: سلسلة household_privacy_learned + purchase_received_scaffold + 140000 + learned_pending_link_scaffold + المايجريشن.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.as_user(p text) returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', json_build_object('role', 'authenticated', 'sub', p)::text, false);
  set role authenticated;
end $$;
grant execute on function pg_temp.as_user(text) to authenticated;
create function pg_temp.server() returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', '{"role":"service_role"}', false); end $$;
create function pg_temp.mine(p_kind text, p_cid text, p_payload jsonb) returns jsonb language sql as $$
  select public.zad_commit_my_intent(p_kind, p_cid, p_payload) $$;
grant execute on function pg_temp.mine(text, text, jsonb) to authenticated;
create function pg_temp.srv(p_kind text, p_cid text, p_src text, p_payload jsonb) returns jsonb language sql as $$
  select public.zad_commit_intent(jsonb_build_object('user_id', 'aaaaaaaa-0000-0000-0000-00000000000a', 'kind', p_kind, 'client_event_id', p_cid, 'source', p_src, 'payload', p_payload)) $$;
create function pg_temp.card(p text, d text) returns jsonb language sql as $$
  select private.zad_resolve_transaction_proposal_impl('aaaaaaaa-0000-0000-0000-00000000000a', p::uuid, d, 'app') $$;
create function pg_temp.prop(p text, cid text, src text default 'model') returns jsonb language sql as $$
  select pg_temp.srv('learned.propose', cid, src, jsonb_build_object('intent_kind', 'money.logged', 'intent_payload', '{"amount":75,"title":"اختبار"}'::jsonb,
    'summary', 'خصم ٧٥ اختبار', 'proposal_id', p)) $$;
create function pg_temp.lp(p text) returns uuid language sql as $$ select id from public.zad_learned_pending where proposal_id = p::uuid order by created_at desc limit 1 $$;
create function pg_temp.txns() returns bigint language sql as $$ select count(*) from public.zad_transactions $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ'), ('aaaaaaaa-0000-0000-0000-00000000000b', 'ب');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000a');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000b');
insert into public.zad_transaction_proposals (id, user_id, status, title, amount) values
  ('99999999-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 'awaiting_confirmation', 'بطاقة ١', 75),
  ('99999999-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-00000000000a', 'awaiting_confirmation', 'بطاقة ٢', 75),
  ('99999999-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-00000000000a', 'awaiting_confirmation', 'بطاقة ٣', 75),
  ('99999999-0000-0000-0000-000000000004', 'aaaaaaaa-0000-0000-0000-00000000000a', 'awaiting_confirmation', 'بطاقة ٤', 75),
  ('99999999-0000-0000-0000-000000000005', 'aaaaaaaa-0000-0000-0000-00000000000a', 'awaiting_confirmation', 'بطاقة ٥', 75),
  ('99999999-0000-0000-0000-000000000006', 'aaaaaaaa-0000-0000-0000-00000000000a', 'posted', 'قديمة', 75),
  ('99999999-0000-0000-0000-0000000000b1', 'aaaaaaaa-0000-0000-0000-00000000000b', 'awaiting_confirmation', 'بتاع ب', 75);

select pg_temp.server();
-- ١) propose مربوط: معلّق، بيتربط، مفيش فلوس، من غير تكرار، ومرفوض لو الاقتراح مش بتاعي أو اتحسم
select pg_temp.check((pg_temp.prop('99999999-0000-0000-0000-000000000001', 'lk:1') ->> 'ok')::boolean, 'linked proposal accepted');
select pg_temp.check((select count(*) = 1 and bool_and(status = 'pending') from public.zad_learned_pending where proposal_id = '99999999-0000-0000-0000-000000000001'), 'linked row pending');
select pg_temp.check(pg_temp.txns() = 0, 'propose wrote no money');
select pg_temp.check((pg_temp.prop('99999999-0000-0000-0000-000000000001', 'lk:1b') -> 'payload' ->> 'duplicate')::boolean, 'second propose for the same card is a duplicate');
select pg_temp.check((select count(*) = 1 from public.zad_learned_pending where proposal_id = '99999999-0000-0000-0000-000000000001'), 'still one pending row');
select pg_temp.check(pg_temp.prop('99999999-0000-0000-0000-0000000000b1', 'lk:o') ->> 'reason' = 'proposal_not_found', 'someone else''s card refused');
select pg_temp.check(pg_temp.prop('99999999-0000-0000-0000-000000000006', 'lk:p') ->> 'reason' = 'proposal_not_awaiting', 'resolved card refused');
select pg_temp.check(pg_temp.prop('not-a-uuid', 'lk:bad') ->> 'reason' = 'bad_proposal_id', 'bad proposal id');
-- النموذج والبنك مايأكدوش المربوط
select pg_temp.check(pg_temp.srv('learned.confirm', 'lk:cm', 'model', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000001'))) ->> 'reason' = 'needs_human', 'model cannot confirm a linked row');
select pg_temp.check(pg_temp.srv('learned.confirm', 'lk:cb', 'bank', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000001'))) ->> 'reason' = 'needs_human', 'bank cannot confirm a linked row');
select pg_temp.check(pg_temp.txns() = 0, 'still no money');

-- ٢) الترتيب الأول: البطاقة الأول، بعدين learned.confirm ⇒ already_resolved وفلوس مرة واحدة
select pg_temp.check((pg_temp.card('99999999-0000-0000-0000-000000000001', 'confirm') ->> 'status') = 'posted', 'card confirm posts');
select pg_temp.check(pg_temp.txns() = 1, 'one money row after the card');
select pg_temp.check((select status = 'confirmed' and decided_at is not null from public.zad_learned_pending where proposal_id = '99999999-0000-0000-0000-000000000001'), 'trigger closed the learned row as confirmed');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lk:t1', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000001'))) ->> 'reason' = 'already_resolved', 'learned.confirm after the card is already_resolved');
reset role;
select pg_temp.check(pg_temp.txns() = 1, 'card-then-learned wrote money once');

-- ٣) الترتيب التاني: learned.confirm الأول، بعدين البطاقة
select pg_temp.server();
select pg_temp.prop('99999999-0000-0000-0000-000000000002', 'lk:2');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.confirm', 'lk:t2', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000002'))) ->> 'ok')::boolean, 'learned.confirm posts the card');
reset role;
select pg_temp.check(pg_temp.txns() = 2, 'one more money row');
select pg_temp.check((select status = 'posted' and transaction_id is not null from public.zad_transaction_proposals where id = '99999999-0000-0000-0000-000000000002'), 'the card is posted through the same path');
select pg_temp.check((select status = 'confirmed' from public.zad_learned_pending where proposal_id = '99999999-0000-0000-0000-000000000002'), 'learned row confirmed');
select pg_temp.check((pg_temp.card('99999999-0000-0000-0000-000000000002', 'confirm') ->> 'already_resolved')::boolean, 'card tap after learned.confirm is already_resolved');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lk:t2b', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000002'))) ->> 'reason' = 'already_resolved', 'second learned.confirm refused');
reset role;
select pg_temp.check(pg_temp.txns() = 2, 'learned-then-card wrote money once');

-- ٤) الرفض بالاتجاهين: مفيش فلوس أبداً
select pg_temp.server();
select pg_temp.prop('99999999-0000-0000-0000-000000000003', 'lk:3');
select pg_temp.card('99999999-0000-0000-0000-000000000003', 'reject');
select pg_temp.check((select status = 'rejected' from public.zad_learned_pending where proposal_id = '99999999-0000-0000-0000-000000000003'), 'card reject closes the learned row');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lk:t3', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000003'))) ->> 'reason' = 'already_resolved', 'cannot confirm after card reject');
reset role;
select pg_temp.server();
select pg_temp.prop('99999999-0000-0000-0000-000000000004', 'lk:4');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.reject', 'lk:t4', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000004'))) ->> 'ok')::boolean, 'learned.reject works');
reset role;
select pg_temp.check((select status = 'rejected' from public.zad_transaction_proposals where id = '99999999-0000-0000-0000-000000000004'), 'learned.reject rejects the card');
select pg_temp.check((pg_temp.card('99999999-0000-0000-0000-000000000004', 'confirm') ->> 'status') = 'rejected', 'card confirm after learned.reject does not post');
select pg_temp.check(pg_temp.txns() = 2, 'rejections wrote no money');

-- ٥) الانتهاء
select pg_temp.server();
select pg_temp.prop('99999999-0000-0000-0000-000000000005', 'lk:5');
update public.zad_transaction_proposals set status = 'expired' where id = '99999999-0000-0000-0000-000000000005';
select pg_temp.check((select status = 'expired' from public.zad_learned_pending where proposal_id = '99999999-0000-0000-0000-000000000005'), 'expiry closes the learned row');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lk:t5', jsonb_build_object('pending_id', pg_temp.lp('99999999-0000-0000-0000-000000000005'))) ->> 'reason' = 'already_resolved', 'cannot confirm after expiry');
select pg_temp.check(jsonb_array_length(public.zad_what_i_learned() -> 'pending') = 0, 'nothing pending');
reset role;
select pg_temp.check(pg_temp.txns() = 2, 'expiry wrote no money');

-- ٦) purchase.received لسه شغال بعد المايجريشن (manual تمام، النموذج مرفوض)
select pg_temp.server();
select pg_temp.check((public.zad_commit_intent(jsonb_build_object('user_id', 'aaaaaaaa-0000-0000-0000-00000000000a', 'kind', 'purchase.received',
  'client_event_id', 'pr:ok', 'source', 'manual', 'payload', jsonb_build_object('purchase', '{"id":"cccccccc-0000-0000-0000-0000000000f1","amount":120,"title":"طلب"}'::jsonb))) ->> 'ok')::boolean, 'purchase.received manual still works');
select pg_temp.check(public.zad_commit_intent(jsonb_build_object('user_id', 'aaaaaaaa-0000-0000-0000-00000000000a', 'kind', 'purchase.received',
  'client_event_id', 'pr:m', 'source', 'model', 'payload', jsonb_build_object('purchase', '{"id":"cccccccc-0000-0000-0000-0000000000f2","amount":120,"title":"طلب"}'::jsonb))) ->> 'reason' = 'manual_only', 'purchase.received from model still refused');
