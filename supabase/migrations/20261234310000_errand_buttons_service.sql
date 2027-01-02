-- Service-role twins for the remaining errand lifecycle buttons so Telegram calls
-- the exact same SQL logic the app buttons call (zad_errand_unavailable,
-- zad_errand_alt_answer, zad_errand_done, zad_errand_approve).
-- Mirrors zad_errand_answer_impl / zad_errand_answer / zad_errand_answer_service
-- from 20261233260000_errand_lifecycle.sql.
-- Rollback: supabase/sql/rollback/20261234310000_errand_buttons_service.sql

-- ── unavailable / propose alternative ────────────────────────────────────────

create or replace function public.zad_errand_unavailable_impl(p_me uuid, p_handoff uuid, p_alt text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype; v_alt text := left(nullif(btrim(coalesce(p_alt, '')), ''), 80);
begin
  if p_me is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> p_me or h.handoff_kind <> 'errand' then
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
revoke all on function public.zad_errand_unavailable_impl(uuid, uuid, text) from public, anon, authenticated;

create or replace function public.zad_errand_unavailable(p_handoff uuid, p_alt text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  return public.zad_errand_unavailable_impl(auth.uid(), p_handoff, p_alt);
end;
$$;
revoke all on function public.zad_errand_unavailable(uuid, text) from public, anon;
grant execute on function public.zad_errand_unavailable(uuid, text) to authenticated;

create or replace function public.zad_errand_unavailable_service(p_user uuid, p_handoff uuid, p_alt text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  return public.zad_errand_unavailable_impl(p_user, p_handoff, p_alt);
end;
$$;
revoke all on function public.zad_errand_unavailable_service(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.zad_errand_unavailable_service(uuid, uuid, text) to service_role;

-- ── answer alternative ───────────────────────────────────────────────────────

create or replace function public.zad_errand_alt_answer_impl(p_me uuid, p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if p_me is null or p_ok is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.from_user_id <> p_me or h.handoff_kind <> 'errand' then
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
revoke all on function public.zad_errand_alt_answer_impl(uuid, uuid, boolean) from public, anon, authenticated;

create or replace function public.zad_errand_alt_answer(p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  return public.zad_errand_alt_answer_impl(auth.uid(), p_handoff, p_ok);
end;
$$;
revoke all on function public.zad_errand_alt_answer(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_alt_answer(uuid, boolean) to authenticated;

create or replace function public.zad_errand_alt_answer_service(p_user uuid, p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  return public.zad_errand_alt_answer_impl(p_user, p_handoff, p_ok);
end;
$$;
revoke all on function public.zad_errand_alt_answer_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_errand_alt_answer_service(uuid, uuid, boolean) to service_role;

-- ── done (bought it) ─────────────────────────────────────────────────────────

create or replace function public.zad_errand_done_impl(p_me uuid, p_handoff uuid, p_paid_from text, p_amount numeric,
  p_item text, p_qty numeric default 1)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype; v_item text; r jsonb;
begin
  if p_me is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  v_item := left(nullif(btrim(coalesce(p_item, '')), ''), 80);
  if p_paid_from not in ('own', 'house') or p_amount is null or p_amount = 'NaN'::numeric
     or p_amount <= 0 or p_amount > 1000000 or v_item is null
     or p_qty is null or p_qty = 'NaN'::numeric or p_qty <= 0 or p_qty > 1000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> p_me or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status in ('done', 'awaiting_approval') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if h.status not in ('accepted', 'alt_accepted', 'approval_declined')
     or (h.status = 'approval_declined' and p_paid_from = 'house') then
    return jsonb_build_object('ok', false, 'reason', 'not_accepted', 'status', h.status);
  end if;

  if p_paid_from = 'house' and not public.zad_holds_responsibility(h.family_id, p_me, 'house_money', p_amount) then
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

  r := public.zad_errand_record(h, p_me, p_amount, v_item, p_qty);
  if coalesce((r ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'reason', coalesce(r ->> 'reason', 'purchase_failed'));
  end if;
  update public.zad_agent_handoffs
     set status = 'done', paid_from = p_paid_from, done_at = now(), item_name = v_item, item_qty = p_qty,
         house_amount = case when p_paid_from = 'house' then round(p_amount, 2) end,
         approved_by = case when p_paid_from = 'house' then p_me end,
         paid_by = p_me, for_user = coalesce(h.for_user, h.from_user_id)
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'done', 'paid_from', p_paid_from);
end;
$$;
revoke all on function public.zad_errand_done_impl(uuid, uuid, text, numeric, text, numeric) from public, anon, authenticated;

create or replace function public.zad_errand_done(p_handoff uuid, p_paid_from text, p_amount numeric,
  p_item text, p_qty numeric default 1)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  return public.zad_errand_done_impl(auth.uid(), p_handoff, p_paid_from, p_amount, p_item, p_qty);
end;
$$;
revoke all on function public.zad_errand_done(uuid, text, numeric, text, numeric) from public, anon;
grant execute on function public.zad_errand_done(uuid, text, numeric, text, numeric) to authenticated;

create or replace function public.zad_errand_done_service(p_user uuid, p_handoff uuid, p_paid_from text, p_amount numeric,
  p_item text, p_qty numeric default 1)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  return public.zad_errand_done_impl(p_user, p_handoff, p_paid_from, p_amount, p_item, p_qty);
end;
$$;
revoke all on function public.zad_errand_done_service(uuid, uuid, text, numeric, text, numeric) from public, anon, authenticated;
grant execute on function public.zad_errand_done_service(uuid, uuid, text, numeric, text, numeric) to service_role;

-- ── approve house money ──────────────────────────────────────────────────────

create or replace function public.zad_errand_approve_impl(p_me uuid, p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype; r jsonb;
begin
  if p_me is null or p_ok is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.handoff_kind <> 'errand'
     or not public.zad_holds_responsibility(h.family_id, p_me, 'house_money', h.house_amount) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status <> 'awaiting_approval' then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if not p_ok then
    update public.zad_agent_handoffs set status = 'approval_declined', approved_by = p_me, house_amount = null,
           paid_from = null where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'approval_declined');
  end if;
  r := public.zad_errand_record(h, p_me, h.house_amount, h.item_name, h.item_qty);
  if coalesce((r ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'reason', coalesce(r ->> 'reason', 'purchase_failed'));
  end if;
  update public.zad_agent_handoffs set status = 'done', approved_by = p_me, paid_by = p_me, done_at = now(),
         for_user = coalesce(h.for_user, h.from_user_id) where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'done', 'paid_from', 'house');
end;
$$;
revoke all on function public.zad_errand_approve_impl(uuid, uuid, boolean) from public, anon, authenticated;

create or replace function public.zad_errand_approve(p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  return public.zad_errand_approve_impl(auth.uid(), p_handoff, p_ok);
end;
$$;
revoke all on function public.zad_errand_approve(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_approve(uuid, boolean) to authenticated;

create or replace function public.zad_errand_approve_service(p_user uuid, p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  return public.zad_errand_approve_impl(p_user, p_handoff, p_ok);
end;
$$;
revoke all on function public.zad_errand_approve_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_errand_approve_service(uuid, uuid, boolean) to service_role;
