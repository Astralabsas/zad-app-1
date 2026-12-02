-- E28 integration: ربط الاقتراح المعلّق (zad_learned_pending) ببطاقة التأكيد (zad_transaction_proposals) عشان نفس الفلوس
-- ماتتكتبش مرتين، أيّ مكان العميل ضغط فيه ومهما كان الترتيب.
--   * zad_learned_pending.proposal_id: learned.propose بياخده من الـpayload (لازم الاقتراح بتاع نفس العميل ولسه awaiting_confirmation).
--   * trigger: أول ما صف الاقتراح يبقى posted / rejected / expired، الصف المعلّق المربوط بيتقفل (confirmed / rejected / expired).
--   * learned.confirm / learned.reject على صف مربوط بيعدّوا على نفس مسار البطاقة (private.zad_resolve_transaction_proposal_impl):
--     القفل على صف الاقتراح وحالته هما حارس التكرار نفسه. لو الاقتراح مش awaiting_confirmation الرد already_resolved ومفيش كتابة.
--   * الصفوف من غير proposal_id (النموذج بيقترح من غير بطاقة) بتمشي بالمنطق القديم بالظبط.
-- مبنية فوق 20261202120000: الدالة القديمة بتتسمّى zad_intent_learned_base وبتفضل هي المنفّذة لكل اللي مالوش علاقة بالربط.
create schema if not exists private;

alter table public.zad_learned_pending add column if not exists proposal_id uuid references public.zad_transaction_proposals(id) on delete set null;
alter table public.zad_learned_pending drop constraint if exists zad_learned_pending_status_check;
alter table public.zad_learned_pending add constraint zad_learned_pending_status_check check (status in ('pending', 'confirmed', 'rejected', 'expired'));
create unique index if not exists zad_learned_pending_proposal_pending_uidx on public.zad_learned_pending (proposal_id) where proposal_id is not null and status = 'pending';

create or replace function private.zad_learned_resolve_from_proposal() returns trigger
language plpgsql security definer set search_path = '' as $fn$
begin
  if new.status in ('posted', 'rejected', 'expired') and new.status is distinct from old.status then
    update public.zad_learned_pending
       set status = case new.status when 'posted' then 'confirmed' when 'rejected' then 'rejected' else 'expired' end, decided_at = now()
     where proposal_id = new.id and status = 'pending';
  end if;
  return new;
end $fn$;
revoke all on function private.zad_learned_resolve_from_proposal() from public, anon, authenticated;
drop trigger if exists zad_learned_resolve_from_proposal on public.zad_transaction_proposals;
create trigger zad_learned_resolve_from_proposal after update of status on public.zad_transaction_proposals
  for each row execute function private.zad_learned_resolve_from_proposal();

do $$
begin
  if to_regprocedure('public.zad_intent_learned_base(uuid,text,jsonb,timestamptz)') is null then
    alter function public.zad_intent_learned(uuid, text, jsonb, timestamptz) rename to zad_intent_learned_base;
  end if;
end $$;
revoke all on function public.zad_intent_learned_base(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

create or replace function public.zad_intent_learned(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_src text := coalesce(p_payload ->> '_source', '');
  v_p jsonb := p_payload - '_source';
  v_prop uuid;
  v_pid uuid;
  v_row public.zad_learned_pending%rowtype;
  v_new public.zad_learned_pending%rowtype;
  v_prow public.zad_transaction_proposals%rowtype;
  v_res jsonb;
  v_txn uuid;
  v_trow jsonb;
  v_action uuid;
begin
  -- propose مربوط ببطاقة
  if p_kind = 'learned.propose' and nullif(btrim(coalesce(v_p ->> 'proposal_id', '')), '') is not null then
    begin
      v_prop := (v_p ->> 'proposal_id')::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_proposal_id');
    end;
    select * into v_prow from public.zad_transaction_proposals where id = v_prop and user_id = p_uid for update;
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'proposal_not_found');
    end if;
    if v_prow.status <> 'awaiting_confirmation' then
      return jsonb_build_object('ok', false, 'reason', 'proposal_not_awaiting');
    end if;
    select * into v_row from public.zad_learned_pending where proposal_id = v_prop and status = 'pending';
    if found then
      return jsonb_build_object('ok', true, 'row_id', v_row.id, 'payload', jsonb_build_object(
        'row_id', v_row.id, 'status', 'pending', 'duplicate', true, 'needs_confirmation', true, 'after', to_jsonb(v_row)));
    end if;
    v_res := public.zad_intent_learned_base(p_uid, p_kind, p_payload - 'proposal_id', p_occurred);
    if (v_res ->> 'ok')::boolean is true then
      update public.zad_learned_pending set proposal_id = v_prop where id = (v_res ->> 'row_id')::uuid;
    end if;
    return v_res;
  end if;

  -- confirm / reject على صف مربوط ببطاقة
  if p_kind in ('learned.confirm', 'learned.reject') then
    begin
      v_pid := (v_p ->> 'pending_id')::uuid;
    exception when others then
      v_pid := null;
    end;
    if v_pid is not null then
      select * into v_row from public.zad_learned_pending where id = v_pid and user_id = p_uid;
      if found and v_row.proposal_id is not null then
        if v_src <> 'manual' then
          return jsonb_build_object('ok', false, 'reason', 'needs_human');
        end if;
        select * into v_prow from public.zad_transaction_proposals where id = v_row.proposal_id and user_id = p_uid for update;
        select * into v_row from public.zad_learned_pending where id = v_pid;
        if v_prow.id is null or v_prow.status <> 'awaiting_confirmation' or v_row.status <> 'pending' then
          -- البطاقة اتحسمت قبل كده (أو العكس): مفيش كتابة، والصف المعلّق بيتقفل على حالة البطاقة لو الـtrigger ماقفلوش.
          if v_prow.id is not null and v_row.status = 'pending' and v_prow.status in ('posted', 'rejected', 'expired') then
            update public.zad_learned_pending
               set status = case v_prow.status when 'posted' then 'confirmed' when 'rejected' then 'rejected' else 'expired' end, decided_at = now()
             where id = v_pid;
          end if;
          return jsonb_build_object('ok', false, 'reason', 'already_resolved');
        end if;

        if p_kind = 'learned.reject' then
          v_res := private.zad_resolve_transaction_proposal_impl(p_uid, v_prow.id, 'reject', 'app');
          select * into v_new from public.zad_learned_pending where id = v_pid;
          return jsonb_build_object('ok', true, 'row_id', v_new.id, 'payload', jsonb_build_object(
            'row_id', v_new.id, 'status', v_new.status, 'proposal_id', v_prow.id, 'before', to_jsonb(v_row), 'after', to_jsonb(v_new)));
        end if;

        -- confirm: نفس مسار البطاقة. القفل فوق + حالة الاقتراح = مفتاح عدم التكرار، فالضغطة التانية بتطلع already_resolved.
        v_res := private.zad_resolve_transaction_proposal_impl(p_uid, v_prow.id, 'confirm', 'app');
        if (v_res ->> 'ok')::boolean is not true or v_res ->> 'status' <> 'posted' then
          return jsonb_build_object('ok', false, 'reason', 'intent_refused', 'detail', jsonb_build_object('reason', coalesce(v_res ->> 'status', 'refused')));
        end if;
        -- الـtrigger قفل الصف المعلّق (confirmed). لو لأي سبب لسه pending نقفله هنا.
        update public.zad_learned_pending set status = 'confirmed', decided_at = now() where id = v_pid and status = 'pending';
        select * into v_new from public.zad_learned_pending where id = v_pid;
        begin
          v_txn := (v_res ->> 'transaction_id')::uuid;
        exception when others then
          v_txn := null;
        end;
        if v_txn is not null then
          select to_jsonb(t) into v_trow from public.zad_transactions t where t.id = v_txn;
          if v_trow is not null then
            v_action := public.zad_learned_action(p_uid, 'learned_confirmed',
              jsonb_build_object('pending_id', v_row.id, 'proposal_id', v_prow.id, 'intent_kind', v_row.intent_kind,
                                 'confidence_level', public.zad_confidence_level(null, v_row.confidence)),
              'zad_transactions', v_txn, null, v_trow, 'أكّدت: ' || v_row.summary);
          end if;
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_txn, 'payload', jsonb_build_object(
          'row_id', v_txn, 'pending_id', v_row.id, 'proposal_id', v_prow.id, 'status', 'confirmed', 'intent_kind', v_row.intent_kind,
          'action_id', v_action, 'before', to_jsonb(v_row), 'after', to_jsonb(v_new)));
      end if;
    end if;
  end if;

  return public.zad_intent_learned_base(p_uid, p_kind, p_payload, p_occurred);
end;
$fn$;
revoke all on function public.zad_intent_learned(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;
