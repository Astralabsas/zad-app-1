-- Owner rule: one purchase = one money row. A receipt photographed one to three days after the bank
-- charged it must still find that charge, so the app can ask «is this the bank charge of <day>?».
-- The window was ±24 hours around the receipt's time; now it is 3 days back and 1 day forward.
-- Same amount rule (±2%), same suggestions, still a read: nothing is linked without an answer.

do $migrate$
declare
  v_def text;
  v_old constant text := 'abs(extract(epoch from c.occurred_at - p_spent_at)) <= 86400';
begin
  select pg_get_functiondef('private.zad_receipt_bank_candidates_impl(uuid, numeric, timestamptz)'::regprocedure) into v_def;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'receipt charge window: expected exactly 1 match of «%»', v_old;
  end if;
  execute replace(v_def, v_old, 'c.occurred_at between p_spent_at - interval ''3 days'' and p_spent_at + interval ''1 day''');
end
$migrate$;
