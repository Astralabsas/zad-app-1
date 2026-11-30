-- E22. بعد سلسلة الباب (money + cash_wallet_scaffold + money_buttons) و receipt_twin_scaffold و 20261130100000_receipt_bank_twin_rpc.sql.
-- بيثبت: السيرفر هو اللي بيجيب مرشحي الفاتورة من قناة البنك (كارت، تحويل إنستاباي، سحب كاش)، حتى لو الفاتورة كاش،
-- والربط/إعادة التصنيف من الباب من غير صف تاني، و«حاجة تانية» مابتتدمجش لوحدها.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('77777777-7777-7777-7777-777777777777'), ('88888888-8888-8888-8888-888888888888');
insert into public.zad_users (id, name) values ('77777777-7777-7777-7777-777777777777', 'أنا'), ('88888888-8888-8888-8888-888888888888', 'غيري');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"77777777-7777-7777-7777-777777777777"}', false);

-- ١) إشعار كارت ثم فاتورة «كاش»: كان بيرجع «مفيش مقابل»، دلوقتي المرشح ظاهر والافتراضي link
insert into public.zad_transactions (id, user_id, amount, title, is_expense, txn_kind, wallet, source_type, merchant_name, created_at)
values ('d0000000-0000-0000-0000-000000000001', '77777777-7777-7777-7777-777777777777', 248.75, 'BDC شراء', true, 'expense', 'card',
        'notification_listener', 'كازيون', now() - interval '2 hours');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(248.75, now(), 'cash')) = 1, 'cash receipt still sees the card notification');
select pg_temp.check(public.zad_receipt_bank_candidates(248.75, now(), 'cash') -> 0 ->> 'suggested' = 'link', 'card payment defaults to link');
select pg_temp.check(public.zad_receipt_bank_candidates(248.75, now(), 'cash') -> 0 ->> 'merchant' = 'كازيون', 'merchant shown');
-- نفس القواعد القديمة: ±٢٪ جوه، و±٢٤ ساعة، ومبلغ بعيد برا
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(252, now(), null)) = 1, 'within 2 percent');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(300, now(), null)) = 0, 'amount too far');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(248.75, now() + interval '30 hours', null)) = 0, 'outside 24 hours');
select pg_temp.check(public.zad_receipt_bank_candidates(0, now(), null) = '[]'::jsonb, 'zero total has no match');
-- مستخدم تاني مايشوفش حاجة
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"88888888-8888-8888-8888-888888888888"}', false);
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(248.75, now(), 'cash')) = 0, 'another user sees nothing');
select set_config('request.jwt.claims', '{}', false);
select pg_temp.check(public.zad_receipt_bank_candidates(248.75, now(), 'cash') = '[]'::jsonb, 'no JWT sees nothing');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"77777777-7777-7777-7777-777777777777"}', false);

-- ٢) تحويل إنستاباي لمحل ثم فاتورة بنك: التحويل مرشح، والربط بيحوّله مصروف من غير صف تاني
insert into public.zad_transactions (id, user_id, amount, title, is_expense, txn_kind, wallet, transfer_to, source_type, created_at)
values ('d0000000-0000-0000-0000-000000000002', '77777777-7777-7777-7777-777777777777', 500, 'إنستاباي', true, 'transfer', 'bank', 'bank',
        'notification_listener', now() - interval '1 hour');
select pg_temp.check(public.zad_receipt_bank_candidates(500, now(), 'bank') -> 0 ->> 'id' = 'd0000000-0000-0000-0000-000000000002', 'instapay transfer is a candidate');
select pg_temp.check(public.zad_receipt_bank_candidates(500, now(), 'bank') -> 0 ->> 'suggested' = 'link', 'instapay payment defaults to link');
select pg_temp.check((select count(*) from public.zad_transactions where user_id = '77777777-7777-7777-7777-777777777777') = 2, 'two rows before linking');
select pg_temp.check((public.zad_commit_my_intent('money.logged', 'receipt_link:1',
  '{"links_to":"d0000000-0000-0000-0000-000000000002","title":"مطعم النيل","category":"مطاعم","merchant_name":"مطعم النيل"}') ->> 'ok')::boolean, 'link ok');
select pg_temp.check((select count(*) from public.zad_transactions where user_id = '77777777-7777-7777-7777-777777777777') = 2, 'linking adds no row');
select pg_temp.check((select txn_kind || '/' || coalesce(transfer_to, '-') || '/' || title || '/' || category from public.zad_transactions
  where id = 'd0000000-0000-0000-0000-000000000002') = 'expense/-/مطعم النيل/مطاعم', 'transfer became the named expense');
select pg_temp.check((public.zad_commit_my_intent('money.logged', 'receipt_link:1',
  '{"links_to":"d0000000-0000-0000-0000-000000000002","title":"مطعم النيل"}') ->> 'duplicate')::boolean, 'same key is a duplicate');
-- سجل مش بتاعي أو مش من البنك = item_not_found وماتلمسش
insert into public.zad_transactions (id, user_id, amount, title, is_expense, txn_kind, source_type)
values ('d0000000-0000-0000-0000-0000000000f1', '88888888-8888-8888-8888-888888888888', 500, 'بتاع الجار', true, 'expense', 'notification_listener'),
       ('d0000000-0000-0000-0000-0000000000f2', '77777777-7777-7777-7777-777777777777', 77, 'يدوي', true, 'expense', 'manual');
select pg_temp.check(public.zad_commit_my_intent('money.logged', 'receipt_link:f1',
  '{"links_to":"d0000000-0000-0000-0000-0000000000f1","title":"x"}') ->> 'reason' = 'item_not_found', 'other user row refused');
select pg_temp.check(public.zad_commit_my_intent('money.logged', 'receipt_link:f2',
  '{"links_to":"d0000000-0000-0000-0000-0000000000f2","title":"x"}') ->> 'reason' = 'item_not_found', 'non-bank row refused');
select pg_temp.check((select title from public.zad_transactions where id = 'd0000000-0000-0000-0000-0000000000f1') = 'بتاع الجار', 'other user row untouched');

-- ٣) سحب كاش: سجل البنك تحويل لكاش ← المقترح treat_as_withdrawal. ومصروف كارت اتقال عنه «دفعت كاش» بيتحوّل سحب
insert into public.zad_transactions (id, user_id, amount, title, is_expense, txn_kind, wallet, transfer_to, source_type, created_at)
values ('d0000000-0000-0000-0000-000000000003', '77777777-7777-7777-7777-777777777777', 1000, 'ATM', true, 'transfer', 'card', 'cash',
        'notification_listener', now() - interval '3 hours');
select pg_temp.check(public.zad_receipt_bank_candidates(1000, now(), 'cash') -> 0 ->> 'suggested' = 'treat_as_withdrawal', 'atm withdrawal suggests withdrawal');
insert into public.zad_transactions (id, user_id, amount, title, is_expense, txn_kind, wallet, source_type, created_at)
values ('d0000000-0000-0000-0000-000000000004', '77777777-7777-7777-7777-777777777777', 300, 'BDC شراء', true, 'expense', 'card',
        'notification_listener', now() - interval '1 hour');
create temp table cash_before as select public.zad_cash_balance('77777777-7777-7777-7777-777777777777') as v;
select pg_temp.check((public.zad_commit_my_intent('money.reclassified_cash_withdrawal', 'receipt_cash:4',
  '{"item_id":"d0000000-0000-0000-0000-000000000004"}') ->> 'ok')::boolean, 'reclassified');
select pg_temp.check((select txn_kind || '/' || transfer_to from public.zad_transactions where id = 'd0000000-0000-0000-0000-000000000004') = 'transfer/cash', 'now a cash withdrawal');
select pg_temp.check(public.zad_cash_balance('77777777-7777-7777-7777-777777777777') = (select v from cash_before) + 300, 'cash wallet got the 300');
select pg_temp.check((public.zad_commit_my_intent('money.reclassified_cash_withdrawal', 'receipt_cash:4b',
  '{"item_id":"d0000000-0000-0000-0000-000000000004"}') -> 'payload' ->> 'replayed')::boolean, 'second reclassification is a replay');
select pg_temp.check(public.zad_commit_my_intent('money.reclassified_cash_withdrawal', 'receipt_cash:f1',
  '{"item_id":"d0000000-0000-0000-0000-0000000000f1"}') ->> 'reason' = 'item_not_found', 'other user row refused for reclassification');
-- الفاتورة الكاش بعد كده تتخصم من الكاش (مرة واحدة)
select pg_temp.check((public.zad_commit_my_intent('money.logged', 'receipt_cash_spend:4',
  '{"amount":300,"title":"بقالة","txn_kind":"expense","wallet":"cash"}') ->> 'ok')::boolean, 'cash expense recorded');
select pg_temp.check(public.zad_cash_balance('77777777-7777-7777-7777-777777777777') = (select v from cash_before), 'cash back to where it was');

-- ٤) مشتريين حقيقيين بنفس المبلغ بينهم ساعات: الاتنين مرشحين، والاختيار «حاجة تانية» مايدمجش حاجة
insert into public.zad_transactions (id, user_id, amount, title, is_expense, txn_kind, wallet, source_type, created_at)
values ('d0000000-0000-0000-0000-000000000011', '77777777-7777-7777-7777-777777777777', 90, 'صيدلية', true, 'expense', 'card', 'notification_listener', now() - interval '6 hours'),
       ('d0000000-0000-0000-0000-000000000012', '77777777-7777-7777-7777-777777777777', 90, 'سوبرماركت', true, 'expense', 'card', 'notification_listener', now() - interval '1 hour');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(90, now(), 'card')) = 2, 'both same-amount purchases are candidates');
select pg_temp.check(public.zad_receipt_bank_candidates(90, now(), 'card') -> 0 ->> 'id' = 'd0000000-0000-0000-0000-000000000012', 'closest in time first');
create temp table rows_before as select count(*) as n from public.zad_transactions where user_id = '77777777-7777-7777-7777-777777777777';
select public.zad_receipt_bank_candidates(90, now(), 'card');
select pg_temp.check((select n from rows_before) = (select count(*) from public.zad_transactions where user_id = '77777777-7777-7777-7777-777777777777'), 'asking for candidates writes nothing');
-- «حاجة تانية» = مصروف جديد، والسجلين الأصليين زي ما هما
select pg_temp.check((public.zad_commit_my_intent('money.logged', 'receipt_separate:1',
  '{"amount":90,"title":"فاتورة تانية","txn_kind":"expense","wallet":"cash"}') ->> 'ok')::boolean, 'separate receipt recorded on its own');
select pg_temp.check((select count(*) from public.zad_transactions where amount = 90 and user_id = '77777777-7777-7777-7777-777777777777') = 3, 'two bank rows and the receipt');
select pg_temp.check((select title from public.zad_transactions where id = 'd0000000-0000-0000-0000-000000000011') = 'صيدلية', 'first bank row untouched');
-- سجل اتربط بشرا بالفعل مايظهرش مرشح تاني ومايتربطش تاني
insert into public.zad_purchases (transaction_id) values ('d0000000-0000-0000-0000-000000000011');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(90, now(), 'card')) = 1, 'a row already linked to a purchase is not offered again');
select pg_temp.check(public.zad_commit_my_intent('money.logged', 'receipt_link:11',
  '{"links_to":"d0000000-0000-0000-0000-000000000011","title":"x"}') ->> 'reason' = 'already_linked', 'already linked refused');

-- ٥) اقتراح مفتوح (إشعار لسه ماتجاوبش) مرشح، والدخل والمرفوض لأ
insert into public.zad_transaction_proposals (user_id, status, txn_kind, amount, title, created_at)
values ('77777777-7777-7777-7777-777777777777', 'awaiting_confirmation', 'expense', 640, 'إشعار', now() - interval '2 hours'),
       ('77777777-7777-7777-7777-777777777777', 'awaiting_confirmation', 'income', 640, 'مرتب', now() - interval '2 hours'),
       ('77777777-7777-7777-7777-777777777777', 'rejected', 'expense', 640, 'اتلغى', now() - interval '2 hours');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(640, now(), 'cash')) = 1, 'only the open expense proposal');
select pg_temp.check(public.zad_receipt_bank_candidates(640, now(), 'cash') -> 0 ->> 'kind' = 'proposal', 'it is a proposal');

select 'receipt_twin_test ok';
