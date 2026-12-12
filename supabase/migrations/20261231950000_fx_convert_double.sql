-- zad_transactions.amount is double precision, but zad_convert_currency only takes
-- numeric, and Postgres has no implicit double -> numeric cast for a function call.
-- So zad_normalize_transaction_currency failed with
--   function public.zad_convert_currency(double precision, text, text) does not exist
-- for every transaction logged in a currency other than the account's (found 12/12
-- by the test-family seed: an Egyptian in Istanbul sending EGP to his parents).
-- No such row was written in the last 60 days on production.
-- The overload keeps the numeric version as the one source of the math.
create or replace function public.zad_convert_currency(p_amount double precision, p_from text, p_to text)
returns double precision
language sql
stable
set search_path = public, pg_temp
as $$
  select public.zad_convert_currency(p_amount::numeric, p_from, p_to)::double precision;
$$;

revoke all on function public.zad_convert_currency(double precision, text, text) from public, anon;
grant execute on function public.zad_convert_currency(double precision, text, text) to authenticated, service_role;
