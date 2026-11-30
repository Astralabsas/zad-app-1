-- E20b: «اختيارات الشيف» تقرا ترند النهارده. القفزات (zad_trend_surges) بتتكتب من zad-trend-surge وكانت service_role بس.
-- الدالة دي للعميل: اسم الصنف وعدد البيوت بس (الجدول عالمي، مفيش هوية)، وحد ٥ بيوت متفحوص هنا تاني.
-- مابتكتبش حاجة. المستهلك: شاشة الشيف (chefTrendItemsProvider في features/recipes).
create or replace function public.zad_chef_trend_items(p_limit integer default 8)
returns table (item_key text, houses integer)
language sql stable security definer set search_path = public as $$
  select s.item_key, s.houses
    from public.zad_trend_surges s
   where auth.uid() is not null
     and s.day = (now() at time zone 'utc')::date
     and s.houses >= 5
   order by s.z desc, s.item_key
   limit least(greatest(coalesce(p_limit, 8), 1), 20);
$$;
revoke all on function public.zad_chef_trend_items(integer) from public, anon, authenticated;
grant execute on function public.zad_chef_trend_items(integer) to authenticated, service_role;
