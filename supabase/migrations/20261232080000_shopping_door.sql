-- خطة ٣.١د: كتابات التطبيق على قايمة التسوق تعدّي من الباب (البوت والتطبيق على طريق واحد).
--
--   shopping.item_added   {id, item_name, quantity?, estimated_price?, is_purchased?, priority?, store?, predicted_days_left?}
--                         id من العميل (uuid)؛ insert ... on conflict (id) do nothing، فالإعادة مابتعملش صف تاني.
--                         لو الـid لصف مش في قايمة العميل (صفه أو عيلته): مرفوض بدل ما يتجاهل بصمت.
--   shopping.item_checked {id, checked}   شطب أو إلغاء شطب. الصف لازم يكون في قايمة العميل.
--
-- نفس شرط RLS بتاع zad_shopping_list بالحرف (20261011140000): صف العميل نفسه، أو صف عيلة هو فيها.
-- الأنواع القديمة (shopping.added/completed/deleted للعقل) زي ما هي. تريجر العميل (20261232050000) سايبه: الاتنين يشتغلوا.
-- Dispatch: تعديل نصي على آخر تعريف لـzad_intent_shopping (زي 20261208000300) وعلى غلاف الموبايل.

create or replace function public.zad_intent_shopping_item(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
  v_name text;
  v_qty numeric;
  v_price numeric;
  v_priority text;
  v_checked boolean;
  v_row public.zad_shopping_list%rowtype;
  v_n int;
begin
  begin
    v_id := (p_payload ->> 'id')::uuid;
  exception when others then
    v_id := null;
  end;
  if v_id is null then
    return jsonb_build_object('ok', false, 'reason', 'item_id_invalid');
  end if;

  if p_kind = 'shopping.item_added' then
    v_name := btrim(coalesce(p_payload ->> 'item_name', ''));
    if length(v_name) < 2 or length(v_name) > 120 then
      return jsonb_build_object('ok', false, 'reason', 'name_invalid');
    end if;
    begin
      v_qty := ceil(coalesce(nullif(p_payload ->> 'quantity', ''), '1')::numeric);
      v_price := coalesce(nullif(p_payload ->> 'estimated_price', ''), '0')::numeric;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'qty_not_positive');
    end;
    if v_qty < 1 then
      return jsonb_build_object('ok', false, 'reason', 'qty_not_positive');
    elsif v_qty > 100 then
      return jsonb_build_object('ok', false, 'reason', 'qty_too_large');
    elsif v_price < 0 then
      return jsonb_build_object('ok', false, 'reason', 'price_invalid');
    end if;
    v_priority := coalesce(nullif(p_payload ->> 'priority', ''), 'medium');
    if v_priority not in ('low', 'medium', 'high') then
      v_priority := 'medium';
    end if;
    insert into public.zad_shopping_list (id, user_id, item_name, quantity, estimated_price, is_purchased, priority, store, predicted_days_left)
    values (v_id, p_uid, v_name, v_qty::int, v_price, coalesce((p_payload ->> 'is_purchased')::boolean, false), v_priority,
            nullif(p_payload ->> 'store', ''), (nullif(p_payload ->> 'predicted_days_left', ''))::numeric)
    on conflict (id) do nothing;
    get diagnostics v_n = row_count;
    if v_n = 0 and not exists (
      select 1 from public.zad_shopping_list s
       where s.id = v_id
         and (s.user_id = p_uid
              or (s.family_id is not null and s.family_id in (select m.family_id from public.family_members m where m.user_id = p_uid)))
    ) then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
    return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', jsonb_build_object('row_id', v_id, 'item_name', v_name, 'quantity', v_qty::int));
  end if;

  -- shopping.item_checked
  if jsonb_typeof(p_payload -> 'checked') is distinct from 'boolean' then
    return jsonb_build_object('ok', false, 'reason', 'checked_invalid');
  end if;
  v_checked := (p_payload ->> 'checked')::boolean;
  select * into v_row from public.zad_shopping_list s
   where s.id = v_id
     and (s.user_id = p_uid
          or (s.family_id is not null and s.family_id in (select m.family_id from public.family_members m where m.user_id = p_uid)))
   for update;
  if v_row.id is null then
    return jsonb_build_object('ok', false, 'reason', 'item_not_found');
  end if;
  update public.zad_shopping_list set is_purchased = v_checked where id = v_id;
  return jsonb_build_object('ok', true, 'row_id', v_id,
    'payload', jsonb_build_object('row_id', v_id, 'before', coalesce(v_row.is_purchased, false), 'after', v_checked));
end;
$fn$;
revoke all on function public.zad_intent_shopping_item(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

do $patch$
declare
  v_def text;
  v_new text;
  v_anchor constant text := 'if p_kind not in (''shopping.added'', ''shopping.completed'', ''shopping.deleted'') then';
begin
  v_def := pg_get_functiondef('public.zad_intent_shopping(uuid, text, jsonb, timestamptz)'::regprocedure);
  if position('zad_intent_shopping_item' in v_def) = 0 then
    if position(v_anchor in v_def) = 0 then
      raise exception 'zad_intent_shopping: anchor not found';
    end if;
    execute replace(v_def, v_anchor,
      'if p_kind in (''shopping.item_added'', ''shopping.item_checked'') then' || chr(10) ||
      '    return public.zad_intent_shopping_item(p_uid, p_kind, p_payload, p_occurred);' || chr(10) ||
      '  end if;' || chr(10) || '  ' || v_anchor);
  end if;

  -- غلاف الموبايل (مش موجود في سلسلة تست الباب لوحده).
  if to_regprocedure('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)') is not null then
    v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
    if position('shopping.item_added' in v_def) = 0 then
      v_new := replace(v_def, 'p_kind not in (', 'p_kind not in (''shopping.item_added'', ''shopping.item_checked'', ');
      if position('shopping.item_added' in v_new) = 0 then
        raise exception 'zad_commit_my_intent: anchor not found for the shopping kinds';
      end if;
      execute v_new;
    end if;
  end if;
end $patch$;
