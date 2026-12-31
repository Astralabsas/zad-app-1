-- Undo of 20261234250000_removed_stays_removed.sql.

-- Restore zad_intent_shopping to its exact 20261121230000 + 20261208000300 + 20261232080000 state.
create or replace function public.zad_intent_shopping(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_row public.zad_shopping_list%rowtype;
  v_qty numeric;
  v_name text;
  v_row_id uuid;
  v_after int;
begin
  if p_kind in ('shopping.item_added', 'shopping.item_checked') then
    return public.zad_intent_shopping_item(p_uid, p_kind, p_payload, p_occurred);
  end if;
  if p_kind not in ('shopping.added', 'shopping.completed', 'shopping.deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind <> 'shopping.added' or nullif(v_payload ->> 'item_id', '') is not null then
    begin
      select * into v_row from public.zad_shopping_list s
       where s.id = (v_payload ->> 'item_id')::uuid
         -- نفس zad_shopping_list_update بالحرف (20261011140000).
         and (s.user_id = p_uid
              or (s.family_id is not null and s.family_id in (select m.family_id from public.family_members m where m.user_id = p_uid)))
       for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
    if p_kind in ('shopping.added', 'shopping.completed') and coalesce(v_row.is_purchased, false) then
      return jsonb_build_object('ok', false, 'reason', 'already_purchased');
    end if;
  end if;

  if p_kind = 'shopping.added' then
    v_name := btrim(coalesce(v_payload ->> 'item_name', ''));
    begin
      v_qty := ceil((v_payload ->> 'quantity')::numeric);
    exception when others then
      v_qty := null;
    end;
    if v_row.id is null and (length(v_name) < 2 or length(v_name) > 120) then
      return jsonb_build_object('ok', false, 'reason', 'name_invalid');
    elsif v_qty is null or v_qty < 1 then
      return jsonb_build_object('ok', false, 'reason', 'qty_not_positive');
    elsif v_qty > 100 then
      return jsonb_build_object('ok', false, 'reason', 'qty_too_large');
    end if;
    if v_row.id is not null then
      v_after := coalesce(v_row.quantity, 1) + v_qty::int;
      update public.zad_shopping_list set quantity = v_after where id = v_row.id;
      v_row_id := v_row.id;
      v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', v_row.quantity, 'after', v_after);
    else
      insert into public.zad_shopping_list (user_id, item_name, quantity, is_purchased)
      values (p_uid, v_name, v_qty::int, false)
      returning id into v_row_id;
      v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'after', v_qty::int);
    end if;
  elsif p_kind = 'shopping.completed' then
    update public.zad_shopping_list set is_purchased = true, stocked_at = case when v_payload ->> 'stocked' = 'true' then now() end where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', false, 'after', true);
  else
    delete from public.zad_shopping_list where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

revoke all on function public.zad_intent_shopping(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

drop function if exists public.zad_shopping_auto_add_guard(uuid, text);
