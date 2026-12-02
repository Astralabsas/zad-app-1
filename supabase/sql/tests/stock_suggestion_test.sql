-- E15: «ضيفه للقايمة» من اقتراح المخزن بتتسجّل وبتتراجع بـzad_agent_undo. بعد stock_suggestion_scaffold.sql والمايجريشن.
-- بابا (admin) وسارة (member) وحمزة (child).
\set ON_ERROR_STOP on
set role authenticated;

-- حمزة قاصر: مرفوض ومفيش أثر.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$ begin
  if (public.zad_stock_suggestion_add('لبن') ->> 'reason') is distinct from 'minor_no_suggestions' then raise exception 'minor added'; end if;
end $$;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; v_action uuid; v_row uuid;
begin
  -- اسم غلط.
  if (public.zad_stock_suggestion_add(' ') ->> 'reason') is distinct from 'bad_item' then raise exception 'blank name accepted'; end if;
  if (public.zad_stock_suggestion_add(null) ->> 'reason') is distinct from 'bad_item' then raise exception 'null name accepted'; end if;

  -- إضافة: سطر واحد وفعل واحد، من غير سعر.
  r := public.zad_stock_suggestion_add('لبن');
  if not (r ->> 'ok')::boolean or (r ->> 'already')::boolean then raise exception 'add: %', r; end if;
  v_action := (r ->> 'action_id')::uuid; v_row := (r ->> 'row_id')::uuid;
  if (select count(*) from public.zad_shopping_list where user_id = '00000000-0000-0000-0000-0000000000a1' and item_name = 'لبن') <> 1 then
    raise exception 'row not written';
  end if;
  if (select count(*) from public.agent_actions where tool_name = 'stock_suggestion_add' and status = 'applied'
        and user_id = '00000000-0000-0000-0000-0000000000a1' and target_table = 'zad_shopping_list' and target_id = v_row) <> 1 then
    raise exception 'action not recorded';
  end if;

  -- نفس الصنف تاني (حروف مختلفة): already، من غير فعل جديد.
  r := public.zad_stock_suggestion_add(' لبن ');
  if not (r ->> 'ok')::boolean or not (r ->> 'already')::boolean then raise exception 'second add: %', r; end if;
  if (select count(*) from public.agent_actions where tool_name = 'stock_suggestion_add') <> 1 then raise exception 'duplicate action'; end if;

  -- التراجع بيمسح السطر؛ مرتين لأ.
  r := public.zad_agent_undo(v_action);
  if not (r ->> 'ok')::boolean then raise exception 'undo: %', r; end if;
  if exists (select 1 from public.zad_shopping_list where id = v_row) then raise exception 'undo left the row'; end if;
  if public.zad_agent_undo(v_action) ->> 'error' is distinct from 'already_undone' then raise exception 'second undo'; end if;
end $$;

-- بابا ماتقدرش يتراجع عن فعل سارة، وسطرها يفضل.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
create temp table _sara_action (id uuid);
grant all on _sara_action to authenticated;
insert into _sara_action select (public.zad_stock_suggestion_add('رز') ->> 'action_id')::uuid;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  if (public.zad_agent_undo((select id from _sara_action)) ->> 'ok')::boolean then raise exception 'another user undid it'; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$ begin
  if not exists (select 1 from public.zad_shopping_list where item_name = 'رز') then raise exception 'foreign undo removed the row'; end if;
end $$;
reset role;
\echo stock_suggestion_test: all checks passed
