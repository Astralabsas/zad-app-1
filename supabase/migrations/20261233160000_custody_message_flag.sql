-- زرار «ابعت للوالد التاني» (8.5): الشاشة بتعرف من هنا إن ميزة الرسايل بين البيتين شغالة.
-- الفرق الوحيد عن آخر تعريف (20261206400000): مفتاح 'can_message' = فلاج family_mesh. قيمة الفلاج نفسها ماتتغيرتش.
-- الرجوع: إعادة تعريف الدالة من 20261206400000.
create or replace function public.zad_custody_view()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
  v_manage boolean;
  v_empty jsonb := jsonb_build_object('can_manage', false, 'links', '[]'::jsonb, 'my_children', '[]'::jsonb, 'children', '[]'::jsonb);
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members where user_id = v_uid limit 1;
  if v_family is null or not public.zad_home_link_adult(v_uid) then
    return v_empty;
  end if;
  v_manage := public.zad_home_link_manager(v_uid, v_family);
  return jsonb_build_object(
    'can_manage', v_manage,
    'can_message', coalesce((select enabled from public.zad_server_flags where key = 'family_mesh'), false),
    'links', coalesce((
      select jsonb_agg(jsonb_build_object('link_id', l.id, 'name',
               (select nullif(btrim(m.alias), '') from public.family_members m
                 where m.user_id = case when l.family_id = v_family then l.accepted_by else l.invited_by end
                   and m.family_id = case when l.family_id = v_family then l.other_family_id else l.family_id end limit 1))
             order by l.created_at, l.id)
        from public.zad_family_links l
       where l.status = 'active' and (l.family_id = v_family or l.other_family_id = v_family)), '[]'::jsonb),
    'my_children', coalesce((
      select jsonb_agg(jsonb_build_object('member_id', m.id, 'name', nullif(btrim(m.alias), '')) order by m.created_at, m.id)
        from public.family_members m
       where v_manage and m.family_id = v_family and public.zad_custody_is_child_member(m.id, v_family)), '[]'::jsonb),
    'children', coalesce((
      select jsonb_agg(jsonb_build_object(
               'child_id', x.id,
               'link_id', x.link_id,
               'home_name', (select nullif(btrim(m.alias), '') from public.family_members m
                              where m.user_id = case when x.link_family = v_family then x.accepted_by else x.invited_by end
                                and m.family_id = x.other_family limit 1),
               'child_name', coalesce(
                  (select nullif(btrim(m.alias), '') from public.family_members m where m.id = x.my_member), x.my_name,
                  (select nullif(btrim(m.alias), '') from public.family_members m where m.id = x.their_member), x.their_name),
               'needs_child', x.my_member is null and x.my_name is null,
               'active', (select public.zad_custody_version(s.id, x.side, now()) || jsonb_build_object(
                                   'today', case when w.side = x.side then 'ours' else 'theirs' end,
                                   'next', to_char(w.next_at at time zone s.timezone, 'YYYY-MM-DD"T"HH24:MI'),
                                   'next_home', case when w.next_side = x.side then 'ours' else 'theirs' end)
                            from public.zad_custody_schedules s, lateral public.zad_custody_at(s.id, now()) w
                           where s.child_id = x.id and s.status = 'active'),
               'pending', (select public.zad_custody_version(s.id, x.side, now())
                                  || jsonb_build_object('mine', s.proposed_family = v_family)
                             from public.zad_custody_schedules s
                            where v_manage and s.child_id = x.id and s.status = 'pending'),
               'delegation', (select jsonb_build_object('delegation_id', d.id, 'status', d.status, 'until', d.until_date,
                                       'ours', d.to_family = v_family, 'mine', d.from_family = v_family)
                                from public.zad_custody_delegations d
                               where d.child_id = x.id and d.ends_at > now()
                                 and (d.status = 'active' or (v_manage and d.status = 'pending'))),
               'can_delegate', v_manage
                 and not exists (select 1 from public.zad_custody_delegations d
                                  where d.child_id = x.id and d.ends_at > now() and d.status in ('pending', 'active'))
                 and exists (select 1 from public.zad_custody_schedules s, lateral public.zad_custody_at(s.id, now()) w
                              where s.child_id = x.id and s.status = 'active' and w.side = x.side))
             order by x.created_at, x.id)
        from (
          select c.id, c.link_id, c.created_at, l.family_id as link_family, l.invited_by, l.accepted_by,
                 case when c.family_a = v_family then 'a' else 'b' end as side,
                 case when c.family_a = v_family then c.family_b else c.family_a end as other_family,
                 case when c.family_a = v_family then c.a_member_id else c.b_member_id end as my_member,
                 case when c.family_a = v_family then c.a_name else c.b_name end as my_name,
                 case when c.family_a = v_family then c.b_member_id else c.a_member_id end as their_member,
                 case when c.family_a = v_family then c.b_name else c.a_name end as their_name
            from public.zad_custody_children c
            join public.zad_family_links l on l.id = c.link_id and l.status = 'active'
           where (c.family_a = v_family or c.family_b = v_family)
             and exists (select 1 from public.zad_custody_schedules s
                          where s.child_id = c.id and (s.status = 'active' or (v_manage and s.status = 'pending')))
        ) x), '[]'::jsonb));
end $$;
revoke all on function public.zad_custody_view() from public, anon;
grant execute on function public.zad_custody_view() to authenticated;
