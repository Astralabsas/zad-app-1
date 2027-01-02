-- 20261234360000: an obligation paid early leaves `committed`, so «المتاح» loses it once.
\set ON_ERROR_STOP on
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
create or replace function public.zad_obligation_next_due(p_recurrence text, p_due_day int, p_due_date date, p_asof date)
  returns date language sql immutable as $$ select p_due_date $$;

\set u '''00000000-0000-0000-0000-0000000000b1'''
\set o '''00000000-0000-0000-0000-00000000c0b1'''
update public.zad_users set country = 'EG', monthly_limit = 20000, cycle_anchor = 'day_of_month',
  cycle_start_day = extract(day from (now() at time zone 'Africa/Cairo')::date - 3)::int where id = :u;
delete from public.zad_transactions where user_id = :u;
delete from public.zad_obligations where user_id = :u;
insert into public.zad_obligations (id, user_id, title, amount, kind, recurrence, due_date, active, confirmed)
values (:o, :u, 'rent', 5000, 'rent', 'monthly', (now() at time zone 'Africa/Cairo')::date + 5, true, true);

create temp table was as select public.zad_budget_state_legacy(:u) as s;
select pg_temp.ok((s ->> 'committed')::numeric = 5000 and (s ->> 'available')::numeric = 15000, 'before paying: reserved') from was;

select pg_temp.ok((public.zad_intent_money_core(:u, 'money.logged', jsonb_build_object(
  'amount', 5000, 'title', 'rent', 'txn_kind', 'expense', 'linked_obligation_id', :o), now()) ->> 'ok')::boolean, 'the door logs it');
select pg_temp.ok((select linked_obligation_id from public.zad_transactions where user_id = :u) = :o, 'and links it');
select pg_temp.ok((a ->> 'committed')::numeric = (b.s ->> 'committed')::numeric - 5000, 'no longer committed')
  from was b, public.zad_budget_state_legacy(:u) a;
select pg_temp.ok((a ->> 'available')::numeric = 15000 and jsonb_array_length(a -> 'committed_items') = 0, 'subtracted once')
  from public.zad_budget_state_legacy(:u) a;

-- Someone else's obligation is not linked.
select public.zad_intent_money_core('00000000-0000-0000-0000-0000000000b2', 'money.logged', jsonb_build_object(
  'amount', 1, 'title', 'x', 'txn_kind', 'expense', 'linked_obligation_id', :o), now());
select pg_temp.ok((select count(*) from public.zad_transactions where linked_obligation_id = :o) = 1, 'own rows only');
