-- E27d: تطبيق توزيع المهام (zad_apply_chore_plan) بقى بيتراجع عنه. كان بيعدّل assigned_to بدون أي أثر في agent_actions، فالمعمل
-- (صفحة عقل زاد) ماكانش هيقدر يقول «ارجع في التوزيع». دلوقتي كل مهمة اتغيّر صاحبها بتتسجّل فعل واحد
-- (tool = family_chore_plan_apply، target = family_chores، previous_state = {family_id, assigned_to القديم}) وzad_agent_undo
-- العام بيرجّع assigned_to (مفيش حاجة جديدة فيه).
--
-- security definer عشان الإدخال في agent_actions (القراية بس للعميل). الفحوصات اللي كانت بتتعمل بالـRLS بقت صريحة: المنادي
-- أدمن في العيلة، المهمة مفتوحة وفي نفس العيلة، والفرد في نفس العيلة. الرد زي الأول + action_ids. مفيش فلوس في التوزيع.

create or replace function public.zad_apply_chore_plan(p_family uuid, p_plan jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_line jsonb;
  v_chore uuid;
  v_member uuid;
  v_old uuid;
  v_done int := 0;
  v_actions uuid[] := '{}';
  v_action uuid;
begin
  if v_uid is null or p_family is null or not (p_family in (select public.get_my_family_ids())) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if not public.zad_is_family_admin(p_family) then
    return jsonb_build_object('ok', false, 'reason', 'admins_only');
  end if;
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' or jsonb_array_length(p_plan) = 0 or jsonb_array_length(p_plan) > 100 then
    return jsonb_build_object('ok', false, 'reason', 'bad_plan');
  end if;

  for v_line in select * from jsonb_array_elements(p_plan) loop
    begin
      v_chore := (v_line ->> 'chore_id')::uuid;
      v_member := (v_line ->> 'member_id')::uuid;
    exception when others then
      raise exception 'bad_plan' using errcode = '22023';
    end;
    if v_chore is null or v_member is null then
      raise exception 'bad_plan' using errcode = '22023';
    end if;
    if not exists (select 1 from public.family_members where id = v_member and family_id = p_family) then
      raise exception 'assignee_not_in_family' using errcode = '42501';
    end if;
    select assigned_to into v_old from public.family_chores
     where id = v_chore and family_id = p_family and not is_completed for update;
    if not found then
      raise exception 'chore_not_open' using errcode = '22023';
    end if;
    update public.family_chores set assigned_to = v_member where id = v_chore;
    if v_old is distinct from v_member then
      insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id,
                                        previous_state, new_state, status, result_summary)
      values (v_uid, 'app_chat', 'family_chore_plan_apply',
              jsonb_build_object('family_id', p_family, 'chore_id', v_chore, 'member_id', v_member),
              'family_chores', v_chore,
              jsonb_build_object('family_id', p_family, 'assigned_to', v_old),
              jsonb_build_object('family_id', p_family, 'assigned_to', v_member),
              'applied', 'chore plan applied')
      returning id into v_action;
      v_actions := v_actions || v_action;
    end if;
    v_done := v_done + 1;
  end loop;

  return jsonb_build_object('ok', true, 'assigned', v_done, 'action_ids', to_jsonb(v_actions));
exception
  when sqlstate '22023' or sqlstate '42501' then
    return jsonb_build_object('ok', false, 'reason', sqlerrm);
end
$$;

revoke all on function public.zad_apply_chore_plan(uuid, jsonb) from public, anon;
grant execute on function public.zad_apply_chore_plan(uuid, jsonb) to authenticated;
