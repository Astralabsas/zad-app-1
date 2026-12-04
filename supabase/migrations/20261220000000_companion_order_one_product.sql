-- One Google order opens one product (item 58a).
--
-- zad_companion_grant_purchase (20261012030000) kept only the order id. A second
-- call with the same order and the same account skipped the ledger write and
-- still granted whatever product it named, so one paid order could open a second
-- item, or `zad_pet_all`, if a caller ever paired the order with another product.
-- The ledger now keeps the product the order was first granted for, and any other
-- product on that order is refused. Nothing already owned is touched.

alter table public.zad_companion_ledger add column if not exists product text;

create or replace function public.zad_companion_grant_purchase(p_user uuid, p_product text, p_order text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_item text;
  v_seeds int := 0;
  v_holder uuid;
  v_bought text;
begin
  if auth.uid() is not null then raise exception 'service only' using errcode = '42501'; end if;
  if coalesce(p_order, '') = '' then return jsonb_build_object('ok', false, 'reason', 'no_order'); end if;
  if p_product ~ '^zad_pet_seeds_[0-9]+$' then
    v_seeds := substring(p_product from '([0-9]+)$')::int;
    if v_seeds not in (500, 2000, 6000) then return jsonb_build_object('ok', false, 'reason', 'unknown_pack'); end if;
  elsif p_product <> 'zad_pet_all' then
    select id into v_item from public.zad_companion_items where play_product = p_product;
    if v_item is null then return jsonb_build_object('ok', false, 'reason', 'unknown_product'); end if;
  end if;

  select user_id into v_holder from public.zad_companion_ledger where source = 'purchase' and ref = p_order;
  if v_holder is not null and v_holder <> p_user then
    return jsonb_build_object('ok', false, 'reason', 'token_already_claimed');
  end if;
  if v_holder is null and public.zad_companion_seed(p_user, 'purchase', p_order, v_seeds) then
    update public.zad_companion_ledger set product = p_product
     where user_id = p_user and source = 'purchase' and ref = p_order;
  end if;
  -- Read after the write: of two calls racing on one order, the second sees the first's product.
  select product into v_bought from public.zad_companion_ledger
   where user_id = p_user and source = 'purchase' and ref = p_order;
  if v_bought <> p_product then
    return jsonb_build_object('ok', false, 'reason', 'order_product_mismatch');
  end if;

  if p_product = 'zad_pet_all' then
    insert into public.zad_companion_owned (user_id, item_id, source)
    select p_user, id, 'purchase' from public.zad_companion_items where kind = 'persona'
    on conflict do nothing;
    return jsonb_build_object('ok', true, 'items', 'all_personas');
  end if;
  if v_item is not null then
    insert into public.zad_companion_owned (user_id, item_id, source) values (p_user, v_item, 'purchase')
    on conflict do nothing;
    return jsonb_build_object('ok', true, 'item', v_item);
  end if;
  return jsonb_build_object('ok', true, 'seeds', v_seeds);
end;
$$;

revoke execute on function public.zad_companion_grant_purchase(uuid, text, text) from public, anon, authenticated;
grant execute on function public.zad_companion_grant_purchase(uuid, text, text) to service_role;
