-- خطة ١.٩: نظرة الأب للعيلة. المتاح الحقيقي لكل فرد بالغ مشارك مصروفه مع المنادي (أو هو نفسه):
-- الحد - المصروف - المحجوز (التزامات واشتراكات)، من zad_budget_state_legacy نفسها. للأدمن بس.
-- المجاميع بس لو كل المعروضين بعملة واحدة؛ غير كده totals = null و mixed_currency = true.
create or replace function public.zad_family_money_view()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_family uuid;
  v_rows jsonb;
  v_cur int;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members
   where user_id = v_me and role = 'admin' limit 1;
  if v_family is null then raise exception 'not_family_admin' using errcode = '42501'; end if;

  select coalesce(jsonb_agg(r.j order by r.is_me desc, r.name), '[]'::jsonb) into v_rows
    from (
      select m.user_id = v_me as is_me, coalesce(nullif(btrim(m.alias), ''), '') as name,
             jsonb_build_object(
               'user_id', m.user_id, 'is_me', m.user_id = v_me,
               'name', coalesce(nullif(btrim(m.alias), ''), ''),
               'currency', s ->> 'currency',
               'limit', (s ->> 'monthly_limit')::numeric, 'spent', (s ->> 'spent')::numeric,
               'reserved', (s ->> 'committed')::numeric, 'available', (s ->> 'available')::numeric) as j
        from public.family_members m
        cross join lateral (select public.zad_budget_state_legacy(m.user_id) as s) b(s)
       where m.family_id = v_family and coalesce(m.role, 'member') <> 'child'
         and public.zad_family_share_granted(v_me, m.user_id, 'spending')
    ) r;

  select count(distinct e ->> 'currency') into v_cur from jsonb_array_elements(v_rows) e;
  return jsonb_build_object('members', v_rows, 'mixed_currency', v_cur > 1,
    'totals', case when v_cur = 1 then (
      select jsonb_build_object('currency', min(e ->> 'currency'),
        'limit', sum((e ->> 'limit')::numeric), 'spent', sum((e ->> 'spent')::numeric),
        'reserved', sum((e ->> 'reserved')::numeric), 'available', sum((e ->> 'available')::numeric))
        from jsonb_array_elements(v_rows) e) end);
end $$;
revoke all on function public.zad_family_money_view() from public, anon;
grant execute on function public.zad_family_money_view() to authenticated;
