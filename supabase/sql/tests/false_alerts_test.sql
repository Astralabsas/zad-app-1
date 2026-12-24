-- 20261233910000: the owner and the customer hear about bank reading only when it really switched off, and a receipt
-- whose prices were written under another shop name is not «a receipt without prices».
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin if not coalesce(ok, false) then raise exception 'FAILED: %', what; end if; raise notice 'ok: %', what; end $$;
create function pg_temp.bank(p_user int, p_state text, p_ago interval) returns void language sql as $$
  insert into public.zad_product_events (user_id, name, at)
  values (('00000000-0000-0000-0000-00000000f00' || p_user)::uuid, 'bank.' || p_state, now() - p_ago) $$;
create function pg_temp.told(p_user int) returns bigint language sql as $$
  select count(*) from public.agent_tasks
   where kind = 'listener_gap_alert' and user_id = ('00000000-0000-0000-0000-00000000f00' || p_user)::uuid $$;

-- f001 never turned it on: opening the app twice without the permission is not news to anyone.
select pg_temp.bank(1, 'off', '30 hours');
select pg_temp.bank(1, 'off', '20 minutes');
select pg_temp.check(pg_temp.told(1) = 0, 'never switched on: the customer is not told it was removed');
select pg_temp.check(public.zad_founder_watch() = 0, 'and neither is the owner');
select pg_temp.check(public.zad_founder_problems() like '%اتقفلت عند 0%', 'nor the weekly report');

-- f002 had it on and lost it: told once, and the later opens say nothing more.
select pg_temp.bank(2, 'flowing', '6 days');
select pg_temp.bank(2, 'off', '5 days');
select pg_temp.check(pg_temp.told(2) = 1, 'switched off: told');
update public.agent_tasks set created_at = now() - interval '5 days';
select pg_temp.bank(2, 'off', '15 minutes');
select pg_temp.check(pg_temp.told(2) = 1, 'still off days later: not told again');
select pg_temp.check(public.zad_founder_watch() = 0, 'still off is not a new switch-off for the owner');

-- Back on, off again: that is news.
select pg_temp.bank(2, 'flowing', '10 minutes');
select pg_temp.bank(2, 'off', '5 minutes');
select pg_temp.check(pg_temp.told(2) = 2, 'switched off again: told again');
select pg_temp.check(public.zad_founder_watch() = 1, 'the owner hears about the real one');
select pg_temp.check((select body like '%عند 1 حساب%' from public._admin_sent where title like '%البنك%'), 'as one account');
select pg_temp.check(public.zad_founder_problems() like '%اتقفلت عند 1%', 'and the weekly report counts it');

-- A dead listener is still told, whatever came before.
select pg_temp.bank(3, 'stalled', '1 minute');
select pg_temp.check(pg_temp.told(3) = 1, 'stalled is unchanged');

-- The mall's name on the receipt, the chain's name on its prices.
insert into public.zad_transactions (user_id, source_type, merchant_name, created_at) values
  ('00000000-0000-0000-0000-00000000f001', 'receipt', 'مول الحسن', now() - interval '2 days'),
  ('00000000-0000-0000-0000-00000000f002', 'receipt', 'بنده', now() - interval '2 days');
insert into public.price_index (item_name, price, currency, user_id, source, store_name, "timestamp")
  values ('لبن', 30, 'EGP', '00000000-0000-0000-0000-00000000f001', 'crowdsource', 'كارفور', now() - interval '2 days 2 minutes');
select pg_temp.check((public.zad_loop_guard() ->> 'receipt_without_prices')::int = 1, 'only the receipt that lost its prices counts');

\echo false_alerts_test: all checks passed
