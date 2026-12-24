-- One purchase, every place it touches. «اشتريت دوا الضغط لماما بـ١٢٠» recorded the money and
-- stopped there: her medicine did not grow, its shopping line and its refill task stayed open,
-- and Telegram's confirm card forgot who it was for.
--
--   1. A purchase line that names a relative's medicine restocks HER row, when she lets the
--      buyer follow her medicines (zad_intent_pharmacy_can_write, the rule for every other write
--      on them). Without that, or for a medicine she keeps private, nothing of hers moves.
--   2. Any restock (a purchase, the app's button, the refill task) ticks the medicine's open
--      shopping line and closes its open refill task.
--   3. telegram_pending_writes keeps the whole proposal, so the confirmed expense is the one
--      the brain understood.
-- Undo: drop trigger zad_restock_closes_the_loop on public.zad_pharmacy_restocks; and put
-- public.zad_pharmacy_restock( back in private.zad_record_purchase_impl.

create or replace function private.zad_pharmacy_restock_for(
  p_user uuid, p_restock uuid, p_item uuid, p_quantity integer,
  p_name text default null, p_unit text default null, p_category text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $fn$
declare
  v_owner uuid;
  v_private boolean;
begin
  select user_id, coalesce(is_private, false) into v_owner, v_private
    from public.zad_pharmacy_items where id = p_item;
  if v_owner is null or v_owner = p_user or v_private
     or not public.zad_intent_pharmacy_can_write(p_user, v_owner) then
    return public.zad_pharmacy_restock(p_user, p_restock, p_item, p_quantity, p_name, p_unit, p_category);
  end if;
  insert into public.zad_pharmacy_restocks (id, user_id, item_id, quantity)
  values (p_restock, v_owner, p_item, p_quantity) on conflict (id) do nothing;
  if not found then
    return jsonb_build_object('ok', true, 'duplicate', true, 'created', false);
  end if;
  update public.zad_pharmacy_items set remaining_quantity = remaining_quantity + p_quantity where id = p_item;
  return jsonb_build_object('ok', true, 'duplicate', false, 'created', false, 'added', p_quantity);
end $fn$;
revoke all on function private.zad_pharmacy_restock_for(uuid, uuid, uuid, integer, text, text, text)
  from public, anon, authenticated, service_role;

do $migrate$
declare
  v_def text;
  v_from constant text := 'v_rx := public.zad_pharmacy_restock(';
begin
  select pg_get_functiondef('private.zad_record_purchase_impl(uuid, jsonb)'::regprocedure) into v_def;
  if position('zad_pharmacy_restock_for(' in v_def) > 0 then return; end if;
  if (length(v_def) - length(replace(v_def, v_from, ''))) / length(v_from) <> 1 then
    raise exception 'one purchase, every place: the restock call was not found exactly once';
  end if;
  execute replace(v_def, v_from, 'v_rx := private.zad_pharmacy_restock_for(');
end
$migrate$;

create or replace function private.zad_restock_closes_the_loop() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $fn$
declare
  v_key text;
  v_family uuid;
begin
  select public.zad_inventory_name_key(name) into v_key from public.zad_pharmacy_items where id = new.item_id;
  select family_id into v_family from public.family_members where user_id = new.user_id limit 1;
  update public.zad_shopping_list s set is_purchased = true
   where s.is_purchased = false and public.zad_inventory_name_key(s.item_name) = v_key
     and (s.user_id = new.user_id or (v_family is not null and s.family_id = v_family));

  -- zad_medicine_task_done logs its restock under the task's own id and closes the task itself.
  perform set_config('zad.family_ledger', 'on', true);
  perform set_config('zad.chore_response', 'on', true);
  perform set_config('zad.medicine_task', 'on', true);
  update public.family_chores
     set is_completed = true, completed_at = now(), completed_by = coalesce(auth.uid(), new.user_id)
   where source_kind = 'medicine_refill' and source_ref = new.item_id and not is_completed and id <> new.id;
  perform set_config('zad.medicine_task', '', true);
  perform set_config('zad.chore_response', '', true);
  perform set_config('zad.family_ledger', '', true);
  return null;
exception when others then
  -- The stock is the fact; what follows from it never undoes it.
  raise warning 'restock follow-up skipped: %', sqlerrm;
  return null;
end $fn$;
revoke all on function private.zad_restock_closes_the_loop() from public, anon, authenticated, service_role;
drop trigger if exists zad_restock_closes_the_loop on public.zad_pharmacy_restocks;
create trigger zad_restock_closes_the_loop after insert on public.zad_pharmacy_restocks
  for each row execute function private.zad_restock_closes_the_loop();

alter table public.telegram_pending_writes add column if not exists input jsonb;
alter table public.telegram_pending_writes drop constraint if exists telegram_pending_writes_input_check;
alter table public.telegram_pending_writes add constraint telegram_pending_writes_input_check
  check (input is null or jsonb_typeof(input) = 'object');
