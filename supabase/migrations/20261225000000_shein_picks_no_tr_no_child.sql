-- بند ٤٩: «بار» SHEIN مايطلعش لتركيا ولا لحساب طفل. الدالة هي هي من 20261201030000 غير الشرط ده
-- (zad_shein_picks للتطبيق بتنادي دي، فالتطبيق والعقل متغطيين من مكان واحد). مفيش جدول جديد.

create or replace function public.zad_shein_picks_for(p_user uuid, p_limit int default 8)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
stable
as $fn$
declare
  v_country text;
  v_limit int := least(greatest(coalesce(p_limit, 8), 1), 20);
  v_needs text;
  v_items jsonb;
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;
  select upper(btrim(country)) into v_country from public.zad_users where id = p_user;
  v_country := coalesce(nullif(v_country, ''), '');

  -- تركيا من غير SHEIN (المالك ٤/١٢)، ووضع الأطفال من غير ترشيح شرا (بند ٤٩).
  if v_country = 'TR' or public.zad_is_minor_user(p_user) then
    return jsonb_build_object('ok', true, 'country', v_country, 'items', '[]'::jsonb);
  end if;

  -- اللي هيخلص عند العميل (نفس مصدر find_deals: zad_home_state.pantry.running_out).
  select coalesce(string_agg(lower(r ->> 'name'), ' '), '') into v_needs
  from public.zad_home_state h,
       lateral jsonb_array_elements(
         case when jsonb_typeof(h.state #> '{pantry,running_out}') = 'array'
              then h.state #> '{pantry,running_out}' else '[]'::jsonb end) r
  where h.user_id = p_user;

  select coalesce(jsonb_agg(jsonb_build_object(
      'id', x.id, 'title', x.title, 'image_url', x.image_url, 'price', x.price, 'currency', x.currency,
      'reason', x.reason, 'web_url', x.url, 'app_url', x.url) order by x.ord), '[]'::jsonb)
  into v_items
  from (
    select p.id, p.title, p.image_url, p.price, p.currency,
           case when n.needed then 'needed' else 'trending' end as reason,
           coalesce(p.affiliate_url, o.affiliate_url, c.u) as url,
           row_number() over (order by (not n.needed), p.trending_rank, p.created_at desc, p.id) as ord
    from public.zad_shein_products p
    cross join lateral (
      select exists (select 1 from unnest(p.need_keywords) k
                     where btrim(k) <> '' and v_needs like '%' || lower(k) || '%') as needed
    ) n
    left join lateral (
      select ao.affiliate_url from public.zad_affiliate_offers ao
      where ao.is_active
        and (v_country = any (ao.target_countries) or 'ALL' = any (ao.target_countries))
      order by (v_country = any (ao.target_countries)) desc, ao.created_at desc limit 1
    ) o on true
    left join lateral (select public.shein_affiliate_url(v_country, p.raw_url) as u) c on true
    where p.is_active
      and p.country = case when exists (
            select 1 from public.zad_shein_products q
            where q.is_active and q.country = v_country and v_country <> '') then v_country else 'ALL' end
      and coalesce(p.affiliate_url, o.affiliate_url, c.u) is not null
    order by ord
    limit v_limit
  ) x;

  return jsonb_build_object('ok', true, 'country', v_country, 'items', v_items);
end
$fn$;

revoke all on function public.zad_shein_picks_for(uuid, int) from public, anon, authenticated;
grant execute on function public.zad_shein_picks_for(uuid, int) to service_role;
