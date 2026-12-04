-- «هيخلص إمتى؟»: 20261020120000_occasional_items أعاد تعريف الدالة من نسخة قديمة، فاتلغى إصلاحين من غير قصد:
--   ١. 20261011150000: المخزن وقايمة التسوق بتوع البيت (مش صفوف العميل بس).
--   ٢. 20261019160000: شرط rate_known اتشال (كان بيخلّي الحارس مايشتغلش خالص).
-- التعديل على النص الحي، وكل جملة لازم تتلاقي مرة واحدة بالظبط، وإلا المايجريشن بتقف.

do $migrate$
declare
  r record;
  v_def text;
  v_pat text;
  v_hits int;
begin
  for r in
    select * from (values
      ('where i.user_id = p_user and coalesce(c.rate_known, false) and c.avg_daily_qty > 0',
       'where (i.user_id = p_user or i.family_id in (select m.family_id from public.family_members m where m.user_id = p_user)) and c.avg_daily_qty > 0'),
      ('where s.user_id = p_user and not coalesce(s.is_purchased, false)',
       'where (s.user_id = p_user or s.family_id in (select m.family_id from public.family_members m where m.user_id = p_user)) and not coalesce(s.is_purchased, false)')
    ) t(old_words, new_text)
  loop
    select pg_get_functiondef('public._agent_predicted_shortage_for_user(uuid)'::regprocedure) into v_def;
    v_pat := regexp_replace(r.old_words, '([.*+?^${}()|\[\]\\])', '\\\1', 'g');
    v_pat := regexp_replace(v_pat, ' ', '\\s+', 'g');
    v_hits := regexp_count(v_def, v_pat);
    if v_hits <> 1 then
      raise exception 'shortage household: % matches for «%», expected 1', v_hits, r.old_words;
    end if;
    execute regexp_replace(v_def, v_pat, r.new_text);
  end loop;
end
$migrate$;
