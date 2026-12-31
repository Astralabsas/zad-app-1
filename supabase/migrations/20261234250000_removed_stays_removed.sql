-- A line the household removed by hand is not added again by Zad for 14 days, and Zad never adds a product that is
-- already open on the household's list under another member or another spelling.
-- Only lines sent with {"automatic": true} are held: the nightly low-stock run and «it ran out». What a customer asks for
-- (chat, app, Telegram, or a standing order such as milk every Friday) is always added, and medicines are not touched.
-- A purchase after the removal lifts it. A line removed after it was ticked as bought is not a removal.
-- Rollback: supabase/sql/rollback/20261234250000_removed_stays_removed.sql

create or replace function public.zad_shopping_auto_add_guard(
  p_user uuid,
  p_item_name text
)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_name text := btrim(coalesce(p_item_name, ''));
  v_canon text;
  v_key text;
  v_families uuid[];
  v_members uuid[];
  v_f uuid;
  v_removed_at timestamptz;
begin
  if p_user is null or v_name = '' then
    return null;
  end if;

  v_canon := private.zad_product_canonical_for(p_user, v_name);
  v_key := public.zad_inventory_name_key(v_canon);
  if v_key = '' then
    return null;
  end if;

  select coalesce(array_agg(distinct m.family_id order by m.family_id), '{}'::uuid[])
    into v_families
    from public.family_members m
   where m.user_id = p_user
     and m.family_id is not null;

  select coalesce(array_agg(distinct x.uid), array[p_user])
    into v_members
    from (
      select p_user as uid
      union
      select m.user_id as uid
        from public.family_members m
       where m.family_id = any(v_families)
         and m.user_id is not null
    ) x;

  -- Serialize concurrent automatic runs for the same household and product identity.
  if cardinality(v_families) > 0 then
    foreach v_f in array v_families loop
      perform pg_advisory_xact_lock(hashtextextended('zad_shop_auto:' || v_f::text || ':' || v_key, 0));
    end loop;
  else
    perform pg_advisory_xact_lock(hashtextextended('zad_shop_auto:' || p_user::text || ':' || v_key, 0));
  end if;

  -- 1. Never create a second open row for the same product identity in the household.
  if exists (
    select 1
      from public.zad_shopping_list s
     where not coalesce(s.is_purchased, false)
       and (s.user_id = any(v_members)
            or (s.family_id is not null and s.family_id = any(v_families)))
       and public.zad_inventory_name_key(private.zad_product_canonical_for(p_user, s.item_name)) = v_key
  ) then
    return 'already_on_list';
  end if;

  -- 2. Find the most recent manual removal in the household inside the 14-day window.
  -- Rows removed when already ticked as bought (is_purchased = true) are not manual removals.
  select max(r.at) into v_removed_at
    from (
      select t.deleted_at as at
        from public.zad_trash t
       where t.table_name = 'zad_shopping_list'
         and t.restored_at is null
         and t.deleted_at > now() - interval '14 days'
         and lower(coalesce(t.row_data ->> 'is_purchased', 'false')) <> 'true'
         and t.user_id = any(v_members)
         and public.zad_inventory_name_key(private.zad_product_canonical_for(p_user, t.row_data ->> 'item_name')) = v_key
      union all
      select e.occurred_at as at
        from public.zad_events e
       where e.kind = 'shopping.deleted'
         and e.user_id = any(v_members)
         and e.occurred_at > now() - interval '14 days'
         and lower(coalesce(e.payload -> 'before' ->> 'is_purchased', 'false')) <> 'true'
         and not exists (
           select 1 from public.zad_trash tr
            where tr.table_name = 'zad_shopping_list'
              and tr.row_id::text = (e.payload ->> 'row_id')
              and tr.restored_at is not null
         )
         and public.zad_inventory_name_key(private.zad_product_canonical_for(p_user, e.payload -> 'before' ->> 'item_name')) = v_key
    ) r;

  if v_removed_at is null then
    return null;
  end if;

  -- 3. A purchase of the same product identity after the removal lifts the hold.
  if exists (
    select 1
      from public.zad_inventory_observations o
     where o.user_id = any(v_members)
       and o.source in ('purchase', 'camera_ocr', 'chat_add')
       and o.observed_at > v_removed_at
       and public.zad_inventory_name_key(private.zad_product_canonical_for(p_user, o.item_name)) = v_key
  ) then
    return null;
  end if;

  if exists (
    select 1
      from public.zad_shopping_list s
     where coalesce(s.is_purchased, false) = true
       and (s.user_id = any(v_members)
            or (s.family_id is not null and s.family_id = any(v_families)))
       and greatest(coalesce(s.stocked_at, '-infinity'::timestamptz), coalesce(s.created_at, '-infinity'::timestamptz)) > v_removed_at
       and public.zad_inventory_name_key(private.zad_product_canonical_for(p_user, s.item_name)) = v_key
  ) then
    return null;
  end if;

  if exists (
    select 1
      from public.zad_events e
      left join public.zad_shopping_list s
        on s.id::text = (e.payload ->> 'row_id')
      left join lateral (
        select tr.row_data ->> 'item_name' as item_name
          from public.zad_trash tr
         where tr.table_name = 'zad_shopping_list'
           and tr.row_id::text = (e.payload ->> 'row_id')
         order by tr.deleted_at desc
         limit 1
      ) tr on s.id is null
     where e.user_id = any(v_members)
       and e.occurred_at > v_removed_at
       and (e.kind = 'shopping.completed'
            or (e.kind = 'shopping.item_checked' and lower(coalesce(e.payload ->> 'after', '')) = 'true'))
       and public.zad_inventory_name_key(private.zad_product_canonical_for(p_user, coalesce(s.item_name, tr.item_name))) = v_key
  ) then
    return null;
  end if;

  return 'recently_removed';
end;
$fn$;

-- Only the door calls it (zad_commit_intent runs as the owner).
revoke all on function public.zad_shopping_auto_add_guard(uuid, text) from public, anon, authenticated, service_role;

-- Latest zad_intent_shopping (20261121230000 + 20261208000300 stocked_at + 20261232080000
-- zad_intent_shopping_item dispatch) plus automatic-add guard on new shopping.added lines.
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
  v_block text;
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
      if v_payload ->> 'automatic' = 'true' then
        v_block := public.zad_shopping_auto_add_guard(p_uid, v_name);
        if v_block is not null then
          return jsonb_build_object('ok', false, 'reason', v_block);
        end if;
      end if;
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
