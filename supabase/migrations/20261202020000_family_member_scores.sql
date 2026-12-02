-- E27b: سكور الفرد 0-100٪ في السيرفر (Dart بيعرض بس) + سمات الفرد ومين المسؤول عنه لصفحة البروفايل.
--
-- السكور = ٣ أجزاء، كل جزء كسر ٠-١، والجزء اللي مش موجود مابيتحسبش (فرد من غير مهام مابيتعاقبش):
--   * مهام والتزامات: المنجز ÷ المسند له (family_chores.assigned_to = family_members.id)، وزنه ٠٫٥
--   * هدف الادخار: للكبار بس (الرصيد ÷ الهدف) وزنه ٠٫٢٥. الطفل مالوش جزء مالي أبداً.
--   * التسبيح: مجموع score أشجار الفرد ÷ ١٠٠، وزنه ٠٫٢٥
-- الرد كسور ونسب وعدّادات بس: مفيش رصيد ولا مبلغ هدف ولا مصروف، فطفلين ماينقارنوش بالفلوس.
--
-- الخصوصية: المنادي لازم يكون عضو في العيلة. القاصر بيشوف نفسه بس. فرد child بيظهر لنفسه وللأدمن بس
-- (نفس مصفوفة zad_view_family_roster). قراية بس، مابتكتبش في أي جدول.
-- i_am_responsible = المنادي أدمن أو هو اللي دعا الفرد (نفس zad_family_i_am_responsible) فيقدر يعدّل السمات.

create or replace function public.zad_view_family_member_scores(p_family uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_admin boolean;
  v_minor boolean;
  r record;
  v_done int; v_total int; v_trees int; v_tree_score bigint;
  v_chores numeric; v_goal numeric; v_tasbiha numeric;
  v_sum numeric; v_weight numeric;
  v_percent int;
  v_members jsonb := '[]'::jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if not exists (select 1 from public.family_members where family_id = p_family and user_id = v_me) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  v_admin := exists (select 1 from public.family_members where family_id = p_family and user_id = v_me and role = 'admin');
  v_minor := public.zad_is_minor_user(v_me);
  for r in
    select f.id, f.user_id, f.role, f.alias, f.balance, f.savings_goal, f.member_kind, f.birth_year, f.invited_by, f.created_at,
           (select coalesce(nullif(btrim(i.alias), ''), nullif(btrim(u.name), ''))
              from public.family_members i left join public.zad_users u on u.id = i.user_id
             where i.family_id = f.family_id and i.user_id = f.invited_by limit 1) as inviter_name
      from public.family_members f
     where f.family_id = p_family
     order by (f.user_id = v_me) desc, f.created_at, f.id
  loop
    continue when v_minor and r.user_id is distinct from v_me;
    continue when r.role = 'child' and r.user_id is distinct from v_me and not v_admin;
    select count(*) filter (where coalesce(c.is_completed, false)), count(*)
      into v_done, v_total
      from public.family_chores c where c.family_id = p_family and c.assigned_to = r.id;
    select count(*), coalesce(sum(t.score), 0) into v_trees, v_tree_score
      from public.family_tasbiha t where r.user_id is not null and t.user_id = r.user_id;
    v_chores := case when v_total = 0 then null else v_done::numeric / v_total end;
    v_goal := case when r.role <> 'child' and coalesce(r.savings_goal, 0) > 0
                   then coalesce(r.balance, 0) / r.savings_goal end;
    v_tasbiha := case when v_trees = 0 then null else v_tree_score::numeric / 100 end;
    v_sum := 0; v_weight := 0;
    if v_chores is not null then v_sum := v_sum + least(greatest(v_chores, 0), 1) * 0.5; v_weight := v_weight + 0.5; end if;
    if v_goal is not null then v_sum := v_sum + least(greatest(v_goal, 0), 1) * 0.25; v_weight := v_weight + 0.25; end if;
    if v_tasbiha is not null then v_sum := v_sum + least(greatest(v_tasbiha, 0), 1) * 0.25; v_weight := v_weight + 0.25; end if;
    v_percent := case when v_weight = 0 then null else round(v_sum / v_weight * 100)::int end;
    v_members := v_members || jsonb_build_array(jsonb_build_object(
      'id', r.id, 'user_id', r.user_id, 'is_me', r.user_id = v_me,
      'percent', v_percent,
      'chores_done', v_done, 'chores_total', v_total,
      'chores_part', v_chores, 'goal_part', v_goal, 'tasbiha_part', v_tasbiha,
      'trees', v_trees,
      'member_kind', r.member_kind, 'birth_year', r.birth_year,
      'invited_by_name', r.inviter_name,
      'i_am_responsible', v_admin or (r.invited_by is not null and r.invited_by = v_me)));
  end loop;
  return jsonb_build_object('ok', true, 'view', 'family_member_scores', 'members', v_members);
end $$;
revoke all on function public.zad_view_family_member_scores(uuid) from public, anon;
grant execute on function public.zad_view_family_member_scores(uuid) to authenticated;
