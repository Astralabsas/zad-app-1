-- خطة ٣.١ج: تعديل الصنف كله وحذفه من التطبيق يعدّوا من الباب (البوت والتطبيق على طريق واحد).
--
--   inventory.updated {id, item_name, quantity?, unit?, category?, member_id?, low_stock_threshold?, expiry_date?,
--                      restock_mode?, restock_cycle_days?}
--                     id من العميل (uuid). موجود في بيت العميل: يتعدّل (الأعمدة اللي في الـpayload بس، فغياب quantity
--                     مايلمسش العدّاد). مش موجود خالص: صف جديد باسم العميل. id لصف بيت تاني: item_not_found.
--                     نفس شرط RLS بتاع zad_inventory بالحرف (20260901010000): صف العميل من غير عيلة، أو صف عيلة هو فيها؛
--                     الإدخال باسمه هو بس. مفيش قيد قاصر على الجدول ده في RLS، فمفيش هنا.
--   inventory.deleted {item_id}   موجود من 20261121220000 (الباب)، واتضاف بس لقايمة غلاف الموبايل.
-- الأنواع القديمة زي ما هي. تريجر العميل (20261232050000) سايبه: الاتنين يشتغلوا.
-- Dispatch: تعديل نصي على آخر تعريف لـzad_intent_inventory وعلى غلاف الموبايل (الاتنين بيرفعوا لو المرساة مش موجودة).

create or replace function public.zad_intent_inventory_updated(p_uid uuid, p_payload jsonb)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
  v_row public.zad_inventory%rowtype;
  v_name text;
  v_qty numeric;
  v_threshold numeric;
  v_cycle integer;
  v_expiry date;
  v_member uuid;
  v_mode text;
begin
  begin
    v_id := (p_payload ->> 'id')::uuid;
  exception when others then
    v_id := null;
  end;
  if v_id is null then
    return jsonb_build_object('ok', false, 'reason', 'item_id_invalid');
  end if;

  v_name := btrim(coalesce(p_payload ->> 'item_name', ''));
  if length(v_name) < 2 or length(v_name) > 120 then
    return jsonb_build_object('ok', false, 'reason', 'name_invalid');
  end if;
  begin
    if nullif(p_payload ->> 'quantity', '') is not null then
      v_qty := round((p_payload ->> 'quantity')::numeric, 3);
      if v_qty < 0 or v_qty > 100000 then
        return jsonb_build_object('ok', false, 'reason', 'qty_invalid');
      end if;
    end if;
    v_threshold := nullif(p_payload ->> 'low_stock_threshold', '')::numeric;
    v_cycle := nullif(p_payload ->> 'restock_cycle_days', '')::integer;
    v_member := nullif(p_payload ->> 'member_id', '')::uuid;
    if nullif(p_payload ->> 'expiry_date', '') is not null then
      if (p_payload ->> 'expiry_date') !~ '^\d{4}-\d{2}-\d{2}$' then
        return jsonb_build_object('ok', false, 'reason', 'expiry_bad_format');
      end if;
      v_expiry := (p_payload ->> 'expiry_date')::date;
    end if;
  exception when others then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end;
  if v_threshold < 0 or v_cycle < 0 then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end if;
  v_mode := nullif(p_payload ->> 'restock_mode', '');
  if v_mode is not null and v_mode not in ('staple', 'occasional') then
    return jsonb_build_object('ok', false, 'reason', 'restock_mode_unknown');
  end if;

  v_row := public.zad_intent_household_item(p_uid, v_id::text);
  begin
    if v_row.id is not null then
      -- الأعمدة اللي اتبعتت بس (زي upsert PostgREST). user_id وfamily_id مابيتغيروش.
      update public.zad_inventory set
        item_name = v_name,
        quantity = case when p_payload ? 'quantity' and v_qty is not null then v_qty else quantity end,
        unit = case when p_payload ? 'unit' then nullif(btrim(p_payload ->> 'unit'), '') else unit end,
        category = case when p_payload ? 'category' then nullif(p_payload ->> 'category', '') else category end,
        member_id = coalesce(v_member, member_id), -- العمود إلزامي: null مايمسحش
        low_stock_threshold = case when p_payload ? 'low_stock_threshold' then v_threshold else low_stock_threshold end,
        expiry_date = case when p_payload ? 'expiry_date' then v_expiry::text else expiry_date end,
        restock_mode = case when p_payload ? 'restock_mode' then v_mode else restock_mode end,
        restock_cycle_days = case when p_payload ? 'restock_cycle_days' then v_cycle else restock_cycle_days end
       where id = v_id;
    elsif exists (select 1 from public.zad_inventory i where i.id = v_id) then
      -- صف بيت تاني: مرفوض من غير ما نقول إنه موجود.
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    else
      insert into public.zad_inventory (id, user_id, item_name, quantity, unit, category, member_id, low_stock_threshold,
                                        expiry_date, restock_mode, restock_cycle_days)
      values (v_id, p_uid, v_name, coalesce(v_qty, 0), coalesce(nullif(btrim(p_payload ->> 'unit'), ''), 'حبة'),
              nullif(p_payload ->> 'category', ''), v_member, v_threshold, v_expiry::text, v_mode, v_cycle);
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'reason', 'item_duplicate');
  when foreign_key_violation then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end;
  return jsonb_build_object('ok', true, 'row_id', v_id,
    'payload', jsonb_build_object('row_id', v_id, 'item_name', v_name, 'created', v_row.id is null));
end;
$fn$;
revoke all on function public.zad_intent_inventory_updated(uuid, jsonb) from public, anon, authenticated, service_role;

do $patch$
declare
  v_def text;
  v_new text;
  v_anchor constant text := 'if p_kind not in (''inventory.added'',';
begin
  v_def := pg_get_functiondef('public.zad_intent_inventory(uuid, text, jsonb, timestamptz)'::regprocedure);
  if position('zad_intent_inventory_updated' in v_def) = 0 then
    if position(v_anchor in v_def) = 0 then
      raise exception 'zad_intent_inventory: anchor not found';
    end if;
    execute replace(v_def, v_anchor,
      'if p_kind = ''inventory.updated'' then' || chr(10) ||
      '    return public.zad_intent_inventory_updated(p_uid, p_payload);' || chr(10) ||
      '  end if;' || chr(10) || '  ' || v_anchor);
  end if;

  -- غلاف الموبايل (مش موجود في سلسلة تست الباب لوحده).
  if to_regprocedure('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)') is not null then
    v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
    if position('inventory.updated' in v_def) = 0 then
      v_new := replace(v_def, 'p_kind not in (', 'p_kind not in (''inventory.updated'', ''inventory.deleted'', ');
      if position('inventory.updated' in v_new) = 0 then
        raise exception 'zad_commit_my_intent: anchor not found for the inventory kinds';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;
