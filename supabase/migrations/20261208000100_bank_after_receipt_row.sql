-- A receipt saved first, then the bank's notification for it, is one payment (owner rule).
-- 20261010160000 widened the duplicate question to 36 hours for receipt rows, recognised as «a shop
-- name and no source_type». Receipts have carried source_type = 'receipt' ('pharmacy' from the camera)
-- since 2026-10-11, so they fell back to the 15-minute window and the bank's message was confirmed into
-- a second expense. The same clause now also takes those rows. Nothing is merged by this: the proposal
-- is marked a suspected duplicate and the customer is asked once.

do $migrate$
declare
  v_def text;
  v_old constant text := 't.source_type is null and t.merchant_name is not null';
begin
  select pg_get_functiondef(p.oid) into v_def
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'private' and p.proname = 'zad_resolve_transaction_proposal_impl';
  if v_def is null or (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'bank after receipt: expected exactly 1 match of «%»', v_old;
  end if;
  execute replace(v_def, v_old,
    '((t.source_type is null and t.merchant_name is not null) or t.source_type in (''receipt'', ''pharmacy''))');
end
$migrate$;
