-- SHEIN على ذوق العميل (بلاغ المالك ١٢/٢٣: «بيعرض حاجات ثابتة»): لما يبقى للعميل منتجات، العناوين الثابتة مابتملاش
-- الصف، واللي من غير صورة في الآخر. نفس دالة 20261231600000 غير كده (تركيا والطفل فاضيين، اللينك اللي بيكسب بس).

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

  select coalesce(string_agg(lower(r ->> 'name'), ' '), '') into v_needs
  from public.zad_home_state h,
       lateral jsonb_array_elements(
         case when jsonb_typeof(h.state #> '{pantry,running_out}') = 'array'
              then h.state #> '{pantry,running_out}' else '[]'::jsonb end) r
  where h.user_id = p_user;

  select coalesce(jsonb_agg(jsonb_build_object(
      'id', u.id, 'title', u.title, 'image_url', u.image_url, 'price', u.price, 'currency', u.currency,
      'reason', u.reason, 'web_url', u.url, 'app_url', u.url, 'page_url', u.page_url) order by u.grp, u.ord), '[]'::jsonb)
  into v_items
  from (
    with mine as (
      -- منتجات العميل نفسه: اللي ليها صورة الأول، وبعدين أحدث يوم (عشان النهارده غير امبارح)، وبعدين الأقرب لاحتياجه.
      select 0 as grp,
             row_number() over (order by (mp.image_url is null), mp.found_at::date desc, s.rank, mp.found_at desc, mp.id) as ord,
             mp.id, mp.title, mp.image_url, mp.price, mp.currency,
             case when mp.signal in ('shopping', 'needed') then 'needed'
                  when mp.signal in ('season', 'trending') then 'trending' else 'liked' end as reason,
             o.affiliate_url as url, mp.page_url
      from public.zad_shein_member_picks mp
      cross join lateral (select case mp.signal when 'shopping' then 1 when 'needed' then 2 when 'liked' then 3
                                                when 'season' then 4 else 5 end as rank) s
      join lateral (
        select ao.affiliate_url from public.zad_affiliate_offers ao
        where ao.is_active
          and (v_country = any (ao.target_countries) or 'ALL' = any (ao.target_countries))
        order by (v_country = any (ao.target_countries)) desc, (ao.category = mp.category) desc, ao.created_at desc
        limit 1
      ) o on true
      where mp.user_id = p_user and mp.expires_at > now()
    ), catalog as (
      -- الكتالوج العام بس لما مفيش للعميل منتج يتعرض.
      select 1 as grp,
             row_number() over (order by (p.image_url is null), (not n.needed), p.trending_rank, p.created_at desc, p.id) as ord,
             p.id, p.title, p.image_url, p.price, p.currency,
             case when n.needed then 'needed' else 'trending' end as reason,
             coalesce(p.affiliate_url, o.affiliate_url, c.u) as url, null::text as page_url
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
      where not exists (select 1 from mine)
        and p.is_active
        and p.country = case when exists (
              select 1 from public.zad_shein_products q
              where q.is_active and q.country = v_country and v_country <> '') then v_country else 'ALL' end
        and coalesce(p.affiliate_url, o.affiliate_url, c.u) is not null
    )
    select * from mine
    union all
    select * from catalog
    order by grp, ord
    limit v_limit
  ) u;

  return jsonb_build_object('ok', true, 'country', v_country, 'items', v_items);
end
$fn$;

revoke all on function public.zad_shein_picks_for(uuid, int) from public, anon, authenticated;
grant execute on function public.zad_shein_picks_for(uuid, int) to service_role;

