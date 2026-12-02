-- E27d: تطبيق توزيع المهام بيتسجّل في agent_actions وبيتراجع عنه بـzad_agent_undo. بعد المايجريشن.
-- بابا (admin)، سارة (member)، حمزة (child)، عمو (member). غريب في عيلة تانية.
\set ON_ERROR_STOP on

insert into public.family_chores (id, family_id, assigned_to, title, is_completed) values
  ('c1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'غسيل المواعين', false),
  ('c1000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'كنس الصالة', false),
  ('c1000000-0000-0000-0000-000000000003', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'خلصت', true),
  ('c1000000-0000-0000-0000-000000000004', 'f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'سارة أصلاً', false);

set role authenticated;

-- سارة مش أدمن: مايطبّقش، ومفيش أثر.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$ begin
  if (public.zad_apply_chore_plan('f0000000-0000-0000-0000-00000000000f',
      '[{"chore_id":"c1000000-0000-0000-0000-000000000001","member_id":"b0000000-0000-0000-0000-0000000000b1"}]') ->> 'reason') <> 'admins_only' then
    raise exception 'member applied a plan';
  end if;
end $$;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; v_a1 uuid; v_a2 uuid; v_n int;
begin
  -- غلط في السطر التاني (مهمة خلصت) ⇒ ولا حاجة اتغيّرت ولا فعل اتسجّل.
  r := public.zad_apply_chore_plan('f0000000-0000-0000-0000-00000000000f',
    '[{"chore_id":"c1000000-0000-0000-0000-000000000001","member_id":"b0000000-0000-0000-0000-0000000000b1"},
      {"chore_id":"c1000000-0000-0000-0000-000000000003","member_id":"b0000000-0000-0000-0000-0000000000b1"}]');
  if (r ->> 'ok')::boolean or r ->> 'reason' <> 'chore_not_open' then raise exception 'completed chore: %', r; end if;
  if (select assigned_to from public.family_chores where id = 'c1000000-0000-0000-0000-000000000001') <> 'a0000000-0000-0000-0000-0000000000a1'
     or (select count(*) from public.agent_actions where tool_name = 'family_chore_plan_apply') <> 0 then
    raise exception 'a refused plan left a trace';
  end if;

  -- فرد من عيلة تانية ⇒ مرفوض.
  r := public.zad_apply_chore_plan('f0000000-0000-0000-0000-00000000000f',
    '[{"chore_id":"c1000000-0000-0000-0000-000000000001","member_id":"d0000000-0000-0000-0000-0000000000d1"}]');
  if r ->> 'reason' <> 'assignee_not_in_family' then raise exception 'foreign assignee: %', r; end if;

  -- التطبيق: ٣ مهام (واحدة بنفس صاحبها = من غير فعل).
  r := public.zad_apply_chore_plan('f0000000-0000-0000-0000-00000000000f',
    '[{"chore_id":"c1000000-0000-0000-0000-000000000001","member_id":"b0000000-0000-0000-0000-0000000000b1"},
      {"chore_id":"c1000000-0000-0000-0000-000000000002","member_id":"c0000000-0000-0000-0000-0000000000c1"},
      {"chore_id":"c1000000-0000-0000-0000-000000000004","member_id":"b0000000-0000-0000-0000-0000000000b1"}]');
  if not (r ->> 'ok')::boolean or (r ->> 'assigned')::int <> 3 or jsonb_array_length(r -> 'action_ids') <> 2 then
    raise exception 'apply: %', r;
  end if;
  if (select assigned_to from public.family_chores where id = 'c1000000-0000-0000-0000-000000000001') <> 'b0000000-0000-0000-0000-0000000000b1'
     or (select assigned_to from public.family_chores where id = 'c1000000-0000-0000-0000-000000000002') <> 'c0000000-0000-0000-0000-0000000000c1' then
    raise exception 'plan not applied';
  end if;
  v_a1 := (r -> 'action_ids' ->> 0)::uuid;
  v_a2 := (r -> 'action_ids' ->> 1)::uuid;
  select count(*) into v_n from public.agent_actions where tool_name = 'family_chore_plan_apply' and status = 'applied'
     and user_id = '00000000-0000-0000-0000-0000000000a1' and target_table = 'family_chores';
  if v_n <> 2 then raise exception 'two actions expected, got %', v_n; end if;

  -- التراجع: الأولى ترجّع بابا، والتانية (حمزة) كمان.
  r := public.zad_agent_undo(v_a1);
  if not (r ->> 'ok')::boolean then raise exception 'undo 1: %', r; end if;
  r := public.zad_agent_undo(v_a2);
  if not (r ->> 'ok')::boolean then raise exception 'undo 2: %', r; end if;
  if (select assigned_to from public.family_chores where id = 'c1000000-0000-0000-0000-000000000001') <> 'a0000000-0000-0000-0000-0000000000a1'
     or (select assigned_to from public.family_chores where id = 'c1000000-0000-0000-0000-000000000002') <> 'a0000000-0000-0000-0000-0000000000a1' then
    raise exception 'undo did not restore the assignee';
  end if;
  -- مرتين لأ.
  if public.zad_agent_undo(v_a1) ->> 'error' <> 'already_undone' then raise exception 'second undo'; end if;
end $$;
reset role;
\echo chore_plan_undo_test: all checks passed
