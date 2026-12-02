-- E15: «ضيفه للقايمة» من اقتراح المخزن (شاشة أرقام السيرفر في صفحة العقل) بيتسجّل في agent_actions، فـzad_agent_undo العام
-- بيشيل السطر (zad_shopping_list معروف له من قبل). من غير فلوس: سطر في قايمة الشرا بكمية ١ ومن غير سعر.
--
-- القواعد:
--  * القاصر مالوش اقتراحات مخزن (ok=false, reason='minor_no_suggestions').
--  * الصنف مفتوح على القايمة فعلاً (نفس الاسم من غير حساسية حروف) = ok:true, already:true من غير فعل جديد ولا تراجع (مفيش حاجة تتراجع).
--  * فعل واحد لكل إضافة: previous_state null (الصف اتعمل جديد) فالتراجع بيمسحه. المصدر app_chat كباقي أفعال الأزرار.
--  * security definer عشان الإدخال في agent_actions (القراية بس للعميل)؛ المنادي من auth.uid() مش من باراميتر.

create or replace function public.zad_stock_suggestion_add(p_item_name text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_name text := btrim(coalesce(p_item_name, ''));
  v_row uuid;
  v_action uuid;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  if public.zad_is_minor_user(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_no_suggestions');
  end if;
  if char_length(v_name) < 2 or char_length(v_name) > 80 then
    return jsonb_build_object('ok', false, 'reason', 'bad_item');
  end if;
  if exists (select 1 from public.zad_shopping_list
              where user_id = v_uid and not coalesce(is_purchased, false) and lower(btrim(item_name)) = lower(v_name)) then
    return jsonb_build_object('ok', true, 'already', true);
  end if;

  insert into public.zad_shopping_list (user_id, item_name, quantity, priority)
  values (v_uid, v_name, 1, 'medium')
  returning id into v_row;

  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id,
                                    previous_state, new_state, status, result_summary)
  values (v_uid, 'app_chat', 'stock_suggestion_add',
          jsonb_build_object('item_name', v_name),
          'zad_shopping_list', v_row, null,
          jsonb_build_object('item_name', v_name, 'quantity', 1),
          'applied', 'ضفت «' || v_name || '» لقايمة الشرا')
  returning id into v_action;

  return jsonb_build_object('ok', true, 'already', false, 'row_id', v_row, 'action_id', v_action);
end
$$;

revoke all on function public.zad_stock_suggestion_add(text) from public, anon;
grant execute on function public.zad_stock_suggestion_add(text) to authenticated;
