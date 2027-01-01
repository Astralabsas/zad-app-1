-- Undo of 20261234310000_errand_buttons_service.sql: restore the standalone
-- definitions from 20261233260000_errand_lifecycle.sql and drop the _service / _impl twins.

create or replace function public.zad_errand_unavailable(p_handoff uuid, p_alt text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype; v_alt text := left(nullif(btrim(coalesce(p_alt, '')), ''), 80);
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> auth.uid() or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status in ('alt_proposed', 'unavailable') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if h.status <> 'accepted' then return jsonb_build_object('ok', false, 'reason', 'not_accepted', 'status', h.status); end if;
  update public.zad_agent_handoffs
     set status = case when v_alt is null then 'unavailable' else 'alt_proposed' end, alt_item = v_alt
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', case when v_alt is null then 'unavailable' else 'alt_proposed' end);
end;
$$;
revoke all on function public.zad_errand_unavailable(uuid, text) from public, anon;
grant execute on function public.zad_errand_unavailable(uuid, text) to authenticated;

create or replace function public.zad_errand_alt_answer(p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_ok is null then return jsonb_build_object('ok', false, 'reason', 'invalid_input'); end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.from_user_id <> auth.uid() or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status <> 'alt_proposed' then return jsonb_build_object('ok', true, 'already', true, 'status', h.status); end if;
  update public.zad_agent_handoffs
     set status = case when p_ok then 'alt_accepted' else 'unavailable' end,
         item_name = case when p_ok then h.alt_item else h.item_name end
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', case when p_ok then 'alt_accepted' else 'unavailable' end);
end;
$$;
revoke all on function public.zad_errand_alt_answer(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_alt_answer(uuid, boolean) to authenticated;

create or replace function public.zad_errand_done(p_handoff uuid, p_paid_from text, p_amount numeric,
  p_item text, p_qty numeric default 1)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); h public.zad_agent_handoffs%rowtype; v_item text; r jsonb;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  v_item := left(nullif(btrim(coalesce(p_item, '')), ''), 80);
  if p_paid_from not in ('own', 'house') or p_amount is null or p_amount = 'NaN'::numeric
     or p_amount <= 0 or p_amount > 1000000 or v_item is null
     or p_qty is null or p_qty = 'NaN'::numeric or p_qty <= 0 or p_qty > 1000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> v_me or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status in ('done', 'awaiting_approval') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if h.status not in ('accepted', 'alt_accepted', 'approval_declined')
     or (h.status = 'approval_declined' and p_paid_from = 'house') then
    return jsonb_build_object('ok', false, 'reason', 'not_accepted', 'status', h.status);
  end if;

  if p_paid_from = 'house' and not public.zad_holds_responsibility(h.family_id, v_me, 'house_money', p_amount) then
    if not exists (select 1 from public.zad_family_responsibilities x
                    where x.family_id = h.family_id and x.domain = 'house_money' and x.revoked_at is null
                      and (x.ends_at is null or x.ends_at > now())) then
      return jsonb_build_object('ok', false, 'reason', 'no_house_money_holder');
    end if;
    update public.zad_agent_handoffs
       set status = 'awaiting_approval', paid_from = 'house', house_amount = round(p_amount, 2),
           item_name = v_item, item_qty = p_qty
     where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'awaiting_approval');
  end if;

  r := public.zad_errand_record(h, v_me, p_amount, v_item, p_qty);
  if coalesce((r ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'reason', coalesce(r ->> 'reason', 'purchase_failed'));
  end if;
  update public.zad_agent_handoffs
     set status = 'done', paid_from = p_paid_from, done_at = now(), item_name = v_item, item_qty = p_qty,
         house_amount = case when p_paid_from = 'house' then round(p_amount, 2) end,
         approved_by = case when p_paid_from = 'house' then v_me end,
         paid_by = v_me, for_user = coalesce(h.for_user, h.from_user_id)
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'done', 'paid_from', p_paid_from);
end;
$$;
revoke all on function public.zad_errand_done(uuid, text, numeric, text, numeric) from public, anon;
grant execute on function public.zad_errand_done(uuid, text, numeric, text, numeric) to authenticated;

create or replace function public.zad_errand_approve(p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); h public.zad_agent_handoffs%rowtype; r jsonb;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_ok is null then return jsonb_build_object('ok', false, 'reason', 'invalid_input'); end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.handoff_kind <> 'errand'
     or not public.zad_holds_responsibility(h.family_id, v_me, 'house_money', h.house_amount) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status <> 'awaiting_approval' then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if not p_ok then
    update public.zad_agent_handoffs set status = 'approval_declined', approved_by = v_me, house_amount = null,
           paid_from = null where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'approval_declined');
  end if;
  r := public.zad_errand_record(h, v_me, h.house_amount, h.item_name, h.item_qty);
  if coalesce((r ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'reason', coalesce(r ->> 'reason', 'purchase_failed'));
  end if;
  update public.zad_agent_handoffs set status = 'done', approved_by = v_me, paid_by = v_me, done_at = now(),
         for_user = coalesce(h.for_user, h.from_user_id) where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'done', 'paid_from', 'house');
end;
$$;
revoke all on function public.zad_errand_approve(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_approve(uuid, boolean) to authenticated;

drop function if exists public.zad_errand_unavailable_service(uuid, uuid, text);
drop function if exists public.zad_errand_unavailable_impl(uuid, uuid, text);
drop function if exists public.zad_errand_alt_answer_service(uuid, uuid, boolean);
drop function if exists public.zad_errand_alt_answer_impl(uuid, uuid, boolean);
drop function if exists public.zad_errand_done_service(uuid, uuid, text, numeric, text, numeric);
drop function if exists public.zad_errand_done_impl(uuid, uuid, text, numeric, text, numeric);
drop function if exists public.zad_errand_approve_service(uuid, uuid, boolean);
drop function if exists public.zad_errand_approve_impl(uuid, uuid, boolean);
