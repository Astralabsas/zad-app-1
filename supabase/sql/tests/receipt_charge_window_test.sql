-- 20261208000000: a receipt photographed up to three days after the bank's charge still finds it.
-- Run after the receipt_twin chain and the migration. Scratch only.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('99999999-9999-9999-9999-999999999999');
insert into public.zad_users (id, name) values ('99999999-9999-9999-9999-999999999999', 'أنا');
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"99999999-9999-9999-9999-999999999999"}', false);
insert into public.zad_transactions (user_id, amount, title, is_expense, txn_kind, wallet, source_type, merchant_name, created_at)
values ('99999999-9999-9999-9999-999999999999', 410, 'شراء', true, 'expense', 'card', 'notification_listener', 'كازيون', now() - interval '70 hours');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(410, now(), 'card')) = 1, 'a charge three days old is found');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(410, now() + interval '4 hours', 'card')) = 0, 'older than three days is not');
select pg_temp.check(jsonb_array_length(public.zad_receipt_bank_candidates(410, now() - interval '100 hours', 'card')) = 0, 'a charge more than a day after the receipt is not');

select 'receipt_charge_window_test ok';
