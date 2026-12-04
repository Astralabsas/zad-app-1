-- باب الشرا كان بيقارن الوحدة بالحرف، فـ«EA» ≠ «قطعة» و«كيلو» ≠ «كجم» وكل فاتورة بتفتح صف جديد.
-- المقارنة بقت بـzad_inventory_unit_key (نفس قاعدة pantryMatch.ts والتطبيق). الوحدة الناقصة لسه بتركب على أي وحدة.
-- صفوف الإنتاج المكررة أصلاً مابتتلمسش. التعديل على النص الحي، ولازم الجملة تتلاقي مرة واحدة بالظبط.

do $migrate$
declare
  v_def text;
  v_old constant text := 'btrim(i.unit) = v_unit';
begin
  select pg_get_functiondef('private.zad_record_purchase_impl(uuid, jsonb)'::regprocedure) into v_def;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'purchase unit key: expected exactly 1 match of «%»', v_old;
  end if;
  execute replace(v_def, v_old, 'public.zad_inventory_unit_key(i.unit) = public.zad_inventory_unit_key(v_unit)');
end
$migrate$;
