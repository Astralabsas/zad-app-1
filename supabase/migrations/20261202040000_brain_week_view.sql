-- E27d: «اتعلّمت الأسبوع ده» و«قرارات تقدر ترجع فيها» في صفحة عقل زاد، من agent_actions الموجود. قراية بس.
--
-- المنادي بيشوف أفعاله هو بس (user_id = auth.uid()): مفيش فرد بيشوف حاجة عن فرد تاني، والقاصر بيشوف أفعاله بس.
-- التصنيف في السيرفر (Dart بيعرض):
--   * learned   : الأدوات اللي زاد اتعلّم بيها حاجة عنك (ملاحظة، ربط ملاحظات، ملفك، مهارة، صنايعي، مواعيد النوم).
--   * decisions : باقي الأفعال المتطبّقة اللي ليها صف مستهدف (فلوس ومخزون ومهام العيلة...).
-- `undoable` بيقرر نفس قواعد zad_agent_undo اللي بتتشاف من برّه: لسه applied، ليه صف مستهدف، مش رد مستلم على مهمة
-- (نهائي)، ومفيش فعل أحدث على نفس الصف. التراجع الفعلي بيتم في zad_agent_undo وهو اللي بيحكم في الآخر.
-- مفيش مبلغ ولا رصيد في الرد غير result_summary اللي زاد كتبه لصاحب الفعل نفسه.

create or replace function public.zad_view_brain_week(p_days integer default 7)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_days integer := least(greatest(coalesce(p_days, 7), 1), 30);
  v_learn text[] := array['remember', 'link_memory', 'update_customer_profile', 'learn_skill',
                          'save_trusted_technician', 'set_sleep_window'];
  v_learned jsonb;
  v_decisions jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  with rows as (
    select a.id, a.seq, a.tool_name, a.source, a.status, a.result_summary, a.created_at, a.target_table, a.target_id,
           (a.status = 'applied' and a.target_table is not null and a.target_id is not null
            and a.tool_name <> 'family_chore_respond'
            and not exists (select 1 from public.agent_actions n
                             where n.user_id = a.user_id and n.target_table = a.target_table
                               and n.target_id = a.target_id and n.seq > a.seq and n.status = 'applied')) as undoable,
           (a.tool_name = any (v_learn)) as is_learned
      from public.agent_actions a
     where a.user_id = v_me and a.status in ('applied', 'undone')
       and a.created_at >= now() - make_interval(days => v_days)
       and (a.tool_name = any (v_learn) or (a.target_table is not null and a.target_id is not null))
     order by a.seq desc limit 200
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'id', id, 'tool_name', tool_name, 'source', source, 'status', status,
      'summary', result_summary, 'created_at', created_at, 'target_table', target_table, 'undoable', undoable) order by seq desc)
      filter (where is_learned), '[]'::jsonb),
    coalesce(jsonb_agg(jsonb_build_object(
      'id', id, 'tool_name', tool_name, 'source', source, 'status', status,
      'summary', result_summary, 'created_at', created_at, 'target_table', target_table, 'undoable', undoable) order by seq desc)
      filter (where not is_learned), '[]'::jsonb)
    into v_learned, v_decisions
    from rows;
  return jsonb_build_object('ok', true, 'view', 'brain_week', 'days', v_days,
                            'learned', v_learned, 'decisions', v_decisions);
end $$;
revoke all on function public.zad_view_brain_week(integer) from public, anon;
grant execute on function public.zad_view_brain_week(integer) to authenticated;
