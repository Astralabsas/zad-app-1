-- E27d: «اتعلّمت الأسبوع ده» وقرارات تقدر ترجع فيها. بعد family_responsibility_scaffold.sql والمايجريشن.
-- بابا (admin) وسارة (member) وحمزة (child). كل واحد بيشوف أفعاله هو بس.
\set ON_ERROR_STOP on

insert into public.agent_actions (id, user_id, tool_name, source, target_table, target_id, status, result_summary, created_at) values
  ('a1000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'remember', 'app_chat', 'zad_memory', '11111111-0000-0000-0000-000000000001', 'applied', 'حفظت إنك بتحب الشاي', now() - interval '1 day'),
  ('a1000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'update_customer_profile', 'app_chat', null, null, 'applied', 'حدّثت ملفك', now() - interval '2 days'),
  ('a1000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', 'log_transaction', 'telegram', 'zad_transactions', '22222222-0000-0000-0000-000000000002', 'applied', 'سجّلت مصروف', now() - interval '1 day'),
  -- فعل أحدث على نفس الصف: القديم مابقاش قابل للتراجع
  ('a1000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000a1', 'update_transaction', 'telegram', 'zad_transactions', '22222222-0000-0000-0000-000000000002', 'applied', 'عدّلت المصروف', now() - interval '12 hours'),
  ('a1000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000a1', 'remember', 'app_chat', 'zad_memory', '11111111-0000-0000-0000-000000000005', 'undone', 'قديمة اتراجع عنها', now() - interval '3 days'),
  ('a1000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-0000000000a1', 'remember', 'app_chat', 'zad_memory', '11111111-0000-0000-0000-000000000006', 'applied', 'أقدم من أسبوع', now() - interval '10 days'),
  ('a1000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-0000000000a1', 'log_transaction', 'app_chat', 'zad_transactions', '22222222-0000-0000-0000-000000000007', 'rejected', 'اترفض', now() - interval '1 day'),
  ('a1000000-0000-0000-0000-000000000008', '00000000-0000-0000-0000-0000000000a1', 'family_chore_respond', 'app_chat', 'family_chores', '33333333-0000-0000-0000-000000000008', 'applied', 'رد نهائي', now() - interval '1 day'),
  ('a1000000-0000-0000-0000-000000000009', '00000000-0000-0000-0000-0000000000b1', 'remember', 'app_chat', 'zad_memory', '11111111-0000-0000-0000-000000000009', 'applied', 'ملاحظة سارة السرية', now() - interval '1 day');

set role authenticated;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_brain_week(7);
  if not (r ->> 'ok')::boolean or (r ->> 'days')::int <> 7 then raise exception 'shape: %', r; end if;
  -- اتعلّم: remember (الأسبوع ده) + remember اتراجع عنه + update_customer_profile من غير صف = ٣. الأقدم من أسبوع بره.
  if jsonb_array_length(r -> 'learned') <> 3 then raise exception 'learned count: %', r -> 'learned'; end if;
  if (select m ->> 'target_table' from jsonb_array_elements(r -> 'learned') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000001') <> 'zad_memory' then
    raise exception 'target_table is carried so the phone can refresh the right screen';
  end if;
  -- الأحدث فعلاً (seq) الأول، زي سجل التعديلات.
  if r -> 'learned' -> 0 ->> 'id' <> 'a1000000-0000-0000-0000-000000000005'
     or r -> 'learned' -> 2 ->> 'id' <> 'a1000000-0000-0000-0000-000000000001' then raise exception 'learned order: %', r -> 'learned'; end if;
  if not (select (m ->> 'undoable')::boolean from jsonb_array_elements(r -> 'learned') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000001') then
    raise exception 'fresh remember is undoable';
  end if;
  -- مفيش صف مستهدف = مش قابل للتراجع
  if (select (m ->> 'undoable')::boolean from jsonb_array_elements(r -> 'learned') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000002') then
    raise exception 'profile update has no row to restore';
  end if;
  -- اللي اتراجع عنه ظاهر بحالته ومش قابل
  if (select m ->> 'status' from jsonb_array_elements(r -> 'learned') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000005') <> 'undone'
     or (select (m ->> 'undoable')::boolean from jsonb_array_elements(r -> 'learned') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000005') then
    raise exception 'undone item is shown as undone and not undoable';
  end if;
  -- قرارات: log + update + الرد النهائي. المرفوض مابيظهرش.
  if jsonb_array_length(r -> 'decisions') <> 3 then raise exception 'decisions count: %', r -> 'decisions'; end if;
  if (select (m ->> 'undoable')::boolean from jsonb_array_elements(r -> 'decisions') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000003') then
    raise exception 'older action with a newer one on the same row is not undoable';
  end if;
  if not (select (m ->> 'undoable')::boolean from jsonb_array_elements(r -> 'decisions') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000004') then
    raise exception 'newest action on the row is undoable';
  end if;
  if (select (m ->> 'undoable')::boolean from jsonb_array_elements(r -> 'decisions') m where m ->> 'id' = 'a1000000-0000-0000-0000-000000000008') then
    raise exception 'a chore answer is final';
  end if;
  -- مفيش فعل سارة عند بابا
  if r::text like '%سارة السرية%' then raise exception 'leak of another member'; end if;
  -- النافذة: ٣٠ يوم بتجيب الأقدم، وفوق ٣٠ بتتقص.
  if jsonb_array_length((public.zad_view_brain_week(30)) -> 'learned') <> 4 then raise exception '30 days'; end if;
  if (public.zad_view_brain_week(999) ->> 'days')::int <> 30 or (public.zad_view_brain_week(null) ->> 'days')::int <> 7 then
    raise exception 'days clamp';
  end if;
end $$;

-- سارة: فعلها هي بس. حمزة (قاصر): مفيش عنده حاجة.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_brain_week();
  if jsonb_array_length(r -> 'learned') <> 1 or jsonb_array_length(r -> 'decisions') <> 0 then raise exception 'sara only her own: %', r; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_brain_week();
  if jsonb_array_length(r -> 'learned') <> 0 or jsonb_array_length(r -> 'decisions') <> 0 then raise exception 'minor sees nothing of others: %', r; end if;
end $$;

-- من غير تسجيل دخول: مرفوض.
reset role;
select set_config('request.jwt.claims', '', false);
set role anon;
do $$ begin
  begin
    perform public.zad_view_brain_week();
    raise exception 'anon must not read';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
\echo brain_week_test: all checks passed
