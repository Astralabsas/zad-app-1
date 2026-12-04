-- «هيخلص إمتى؟» كانت بتربط المخزن بالاستهلاك وبقايمة التسوق بـlower(trim())، فـ«القهوة» و«قهوه» صنفين.
-- الربط بقى بـzad_inventory_name_key. لو المتعلّم عنده أكتر من تهجئة، صف استهلاك واحد بس (اللي ليه معدل، ثم
-- المطابق بالحرف، ثم الأحدث) عشان الصنف مايتقالش مرتين. ربط أسعار الجمهور (أرضية الـ٣ بيوت) زي ما هو.
-- التعديل على النص الحي (بعد 20261203160000)، وكل جملة لازم تتلاقي مرة واحدة بالظبط.

do $migrate$
declare
  r record;
  v_def text;
  v_pat text;
  v_hits int;
begin
  for r in
    select * from (values
      ('join public.zad_consumption c on c.user_id = i.user_id and lower(trim(c.item_name)) = lower(trim(i.item_name))',
       'join lateral (
      select zc.avg_daily_qty
      from public.zad_consumption zc
      where zc.user_id = i.user_id
        and public.zad_inventory_name_key(zc.item_name) = public.zad_inventory_name_key(i.item_name)
      order by (zc.avg_daily_qty > 0) desc, (lower(trim(zc.item_name)) = lower(trim(i.item_name))) desc, zc.last_computed_at desc
      limit 1
    ) c on true'),
      ('and lower(trim(s.item_name)) = lower(trim(i.item_name))',
       'and public.zad_inventory_name_key(s.item_name) = public.zad_inventory_name_key(i.item_name)')
    ) t(old_words, new_text)
  loop
    select pg_get_functiondef('public._agent_predicted_shortage_for_user(uuid)'::regprocedure) into v_def;
    v_pat := regexp_replace(r.old_words, '([.*+?^${}()|\[\]\\])', '\\\1', 'g');
    v_pat := regexp_replace(v_pat, ' ', '\\s+', 'g');
    v_hits := regexp_count(v_def, v_pat);
    if v_hits <> 1 then
      raise exception 'shortage name key: % matches for «%», expected 1', v_hits, r.old_words;
    end if;
    execute regexp_replace(v_def, v_pat, r.new_text);
  end loop;
end
$migrate$;
