-- «بار» SHEIN (طلب المالك ٢٩/١١): منتجات ترند ومنتجات العميل محتاجها، حسب بلد حسابه، ولكل الدول.
-- القاعدة: منتجات بلد العميل لو فيه (country = كود البلد)، وإلا المنتجات العامة (country = 'ALL'). مفيش بلد من غير نتيجة
-- (غير لو مفيش لينك أفلييت خالص). نفس الشيء للينك: عرض اللوحة اللي بلد العميل في target_countries بتاعه، وإلا أحدث عرض شغال
-- (لينك onelink واحد عالمي، SHEIN بتوجّه العميل لسوق بلده بنفسها).
--
-- الجدول zad_shein_products كتالوج بسيط يتحدّث من service_role بس (القراية للمسجّلين). مفيش فيه لينك أفلييت:
-- لينك الكسب بييجي من zad_affiliate_offers (لوحة SHEIN بتاعة المالك، onelink.shein.com، فيها koc_id).
-- ماحدّش بيركّب باراميتر على رابط منتج عادي (shein-link-converter/shein.ts: ملوش أثر معروف)، فالمنتج من غير لينك
-- لوحة في بلده مابيطلعش.
--   - لو المنتج ليه affiliate_url بتاعه (لوحة المنتج نفسه) بيتاخد، وإلا أنسب عرض شغال في بلده (نفس الفئة الأول، وإلا الأحدث).
--   - app_url = نفس الـonelink: ده universal link من لوحة SHEIN، بيفتح تطبيق SHEIN على أندرويد وiOS لو متثبت
--     وبيرجع للويب لو لأ. مفيش scheme مخترع (shein://) لأن مفيش ما يثبت شكله.
--
-- zad_shein_picks_for(p_user, p_limit): service_role بس (zad-brain). zad_shein_picks(p_limit): للمسجّل، المستخدم من auth.uid().

create table if not exists public.zad_shein_products (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 1 and 120),
  image_url text check (image_url is null or image_url ~ '^https://'),
  -- سعر اختياري (الصفحة هي المرجع)؛ مفيش سعر = السعر على الصفحة.
  price numeric check (price is null or price >= 0),
  currency text check (currency is null or currency ~ '^[A-Z]{3}$'),
  country text not null default 'ALL' check (country ~ '^([A-Z]{2}|ALL)$'),
  category text not null default 'fashion_home',
  -- كلمات لو ظهرت في نواقص العميل المنتج يتحسب «محتاجه».
  need_keywords text[] not null default '{}',
  trending_rank int not null default 100,
  affiliate_url text check (affiliate_url is null
    or affiliate_url ~ '^https://onelink\.shein\.com/[0-9]+/[A-Za-z0-9]+/?(\?|$)'),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create index if not exists zad_shein_products_country_idx
  on public.zad_shein_products (country, trending_rank) where is_active;

alter table public.zad_shein_products enable row level security;
drop policy if exists zad_shein_products_read on public.zad_shein_products;
create policy zad_shein_products_read on public.zad_shein_products
  for select to authenticated using (is_active);
revoke all on public.zad_shein_products from anon;
revoke insert, update, delete on public.zad_shein_products from authenticated;
grant select on public.zad_shein_products to authenticated;
grant all on public.zad_shein_products to service_role;

-- بذور صغيرة: عناوين بس، من غير صور ولا أسعار ولا لينكات (دي بتيجي من المالك/اللوحة).
insert into public.zad_shein_products (title, country, category, need_keywords, trending_rank)
select v.title, 'ALL', v.category, v.kw, v.rank
from (values
  ('طقم مفارش سرير', 'fashion_home', array['مفارش','ملايات','سرير'], 1),
  ('علب تخزين للمطبخ', 'fashion_home', array['علب','تخزين','مطبخ','حفظ'], 2),
  ('فستان صيفي مشجر', 'fashion_home', array[]::text[], 3),
  ('ملابس أطفال قطن', 'fashion_home', array['اطفال','أطفال','بيبي'], 4),
  ('منظم أدراج', 'fashion_home', array['منظم','ادراج','أدراج'], 5)
) as v(title, category, kw, rank)
where not exists (select 1 from public.zad_shein_products);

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
           coalesce(p.affiliate_url, o.affiliate_url) as url,
           row_number() over (order by (not n.needed), p.trending_rank, p.created_at desc, p.id) as ord
    from public.zad_shein_products p
    cross join lateral (
      select exists (select 1 from unnest(p.need_keywords) k
                     where btrim(k) <> '' and v_needs like '%' || lower(k) || '%') as needed
    ) n
    left join lateral (
      select ao.affiliate_url from public.zad_affiliate_offers ao
      where ao.is_active
      order by (v_country = any (ao.target_countries)) desc, (ao.category = p.category) desc, ao.created_at desc limit 1
    ) o on true
    where p.is_active
      and p.country = case when exists (
            select 1 from public.zad_shein_products q
            where q.is_active and q.country = v_country and v_country <> '') then v_country else 'ALL' end
      and coalesce(p.affiliate_url, o.affiliate_url) is not null
    order by ord
    limit v_limit
  ) x;

  return jsonb_build_object('ok', true, 'country', v_country, 'items', v_items);
end
$fn$;

create or replace function public.zad_shein_picks(p_limit int default 8)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
stable
as $fn$
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;
  return public.zad_shein_picks_for(auth.uid(), p_limit);
end
$fn$;

revoke all on function public.zad_shein_picks_for(uuid, int) from public, anon, authenticated;
grant execute on function public.zad_shein_picks_for(uuid, int) to service_role;
revoke all on function public.zad_shein_picks(int) from public, anon;
grant execute on function public.zad_shein_picks(int) to authenticated, service_role;
