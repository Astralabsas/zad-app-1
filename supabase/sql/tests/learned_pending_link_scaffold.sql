-- 20261202150000 (ربط المعلّق ببطاقة الاقتراح) فوق: household_privacy_learned_scaffold + 20261202120000 + purchase_received_scaffold + 20261202140000.
-- private.zad_resolve_transaction_proposal_impl الحقيقية برا السلسلة (13KB متعدّلة عبر ٥ مايجريشنز): ده بديل بنفس العقد اللي
-- المايجريشن بتعتمد عليه: قفل صف الاقتراح، posted/rejected = already_resolved، confirm بيكتب صف واحد في zad_transactions ويقفل
-- الاقتراح posted، reject بيقفله rejected، والرد jsonb فيه ok/status/transaction_id. Never against live.
\set ON_ERROR_STOP on
create schema if not exists private;
create or replace function private.zad_resolve_transaction_proposal_impl(p_user uuid, p_proposal uuid, p_decision text, p_channel text)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v public.zad_transaction_proposals%rowtype; v_tx uuid;
begin
  select * into v from public.zad_transaction_proposals where id = p_proposal and user_id = p_user for update;
  if not found then raise exception 'proposal not found' using errcode = 'P0002'; end if;
  if v.status = 'posted' then
    return jsonb_build_object('ok', true, 'status', 'posted', 'proposal_id', v.id, 'transaction_id', v.transaction_id, 'already_resolved', true);
  elsif v.status = 'rejected' then
    return jsonb_build_object('ok', true, 'status', 'rejected', 'proposal_id', v.id, 'transaction_id', null, 'already_resolved', true);
  elsif v.status = 'expired' then
    return jsonb_build_object('ok', false, 'status', 'expired', 'proposal_id', v.id);
  end if;
  if p_decision = 'reject' then
    update public.zad_transaction_proposals set status = 'rejected' where id = v.id;
    return jsonb_build_object('ok', true, 'status', 'rejected', 'proposal_id', v.id, 'transaction_id', null, 'already_resolved', false);
  end if;
  insert into public.zad_transactions (user_id, amount, title) values (p_user, v.amount, v.title) returning id into v_tx;
  update public.zad_transaction_proposals set status = 'posted', transaction_id = v_tx where id = v.id;
  return jsonb_build_object('ok', true, 'status', 'posted', 'proposal_id', v.id, 'transaction_id', v_tx, 'already_resolved', false);
end $fn$;
