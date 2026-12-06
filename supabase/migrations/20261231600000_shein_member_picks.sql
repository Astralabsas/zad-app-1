-- بند ٣٤ (المالك ٢٠٢٦-١٢-٠٦): SHEIN من غير كتالوج ثابت. زاد بيدوّر لكل عميل على اللي يخصه (قايمة الشراء، اللي هيخلص،
-- اللي بيحبه، الموسم، الرائج) ويحفظ هنا المنتجات اللي لقاها: صفحة المنتج وعنوانه وصورته من صفحته، والسعر بس لو اتقرا.
--
-- الخصوصية: الصف بتاع صاحبه بس (من غير أي قراية لعميل، والـRPC بيرجّع لصاحب الحساب بس). حساب الطفل وتركيا بيرجعوا
-- فاضيين زي ما هم (20261225000000). الكتابة من service_role بس (zad-brain، أكشن shein_refresh).
--
-- اللينك اللي بيكسب: **لينك لوحة SHEIN الشغال** (zad_affiliate_offers، onelink فيه koc_id) المناسب لبلد العميل وفئة
-- المنتج، مش لينك صفحة المنتج. صفحة المنتج هنا للصورة والعنوان بس ومابتتبعتش للعميل. مفيش لينك لوحة في بلده = مفيش منتج.

create table if not exists public.zad_shein_member_picks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  page_url text not null check (page_url ~ '^https://([a-z0-9-]+\.)*shein\.com/' and char_length(page_url) <= 500),
  title text not null check (char_length(title) between 1 and 120),
  image_url text check (image_url is null or (image_url ~ '^https://' and char_length(image_url) <= 500)),
  -- من الصفحة أو نتيجة البحث لما اتقرا فعلاً؛ غير كده null.
  price numeric check (price is null or price >= 0),
  currency text check (currency is null or currency ~ '^[A-Z]{3}$'),
  category text not null default 'fashion_home',
  -- إيه اللي جاب المنتج ده: shopping قايمة الشراء، needed اللي هيخلص، liked اللي بيحبه، season الموسم، trending الرائج.
  signal text not null check (signal in ('shopping', 'needed', 'liked', 'season', 'trending')),
  found_at timestamptz not null default now(),
  expires_at timestamptz not null,
  unique (user_id, page_url)
);

create index if not exists zad_shein_member_picks_user_idx
  on public.zad_shein_member_picks (user_id, expires_at desc);

alter table public.zad_shein_member_picks enable row level security;
revoke all on public.zad_shein_member_picks from anon, authenticated;
grant all on public.zad_shein_member_picks to service_role;

-- نفس الدالة من 20261225000000 (تركيا والطفل فاضيين) + منتجات العميل نفسه الأول، بلينك لوحة بلده وفئة المنتج.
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
   select z.* from (
    select * from (
      -- منتجات العميل نفسه: الأحدث والأقرب لاحتياجه الأول.
      select 0 as grp,
             row_number() over (order by s.rank, mp.found_at desc, mp.id) as ord,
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
      order by ord
      limit v_limit
    ) mine
    union all
    select * from (
      select 1 as grp,
             row_number() over (order by (not n.needed), p.trending_rank, p.created_at desc, p.id) as ord,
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
      where p.is_active
        and p.country = case when exists (
              select 1 from public.zad_shein_products q
              where q.is_active and q.country = v_country and v_country <> '') then v_country else 'ALL' end
        and coalesce(p.affiliate_url, o.affiliate_url, c.u) is not null
      order by ord
      limit v_limit
    ) catalog
   ) z
   order by z.grp, z.ord
   limit v_limit
  ) u;

  return jsonb_build_object('ok', true, 'country', v_country, 'items', v_items);
end
$fn$;

revoke all on function public.zad_shein_picks_for(uuid, int) from public, anon, authenticated;
grant execute on function public.zad_shein_picks_for(uuid, int) to service_role;

-- التطبيق: نفس الرد من غير page_url (صفحة المنتج للصورة والعنوان بس، والعميل مايستلمهاش من هنا).
create or replace function public.zad_shein_picks(p_limit int default 8)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
stable
as $fn$
declare
  r jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;
  r := public.zad_shein_picks_for(auth.uid(), p_limit);
  if r ->> 'ok' is distinct from 'true' then
    return r;
  end if;
  return jsonb_set(r, '{items}', coalesce(
    (select jsonb_agg(e - 'page_url') from jsonb_array_elements(r -> 'items') e), '[]'::jsonb));
end
$fn$;

revoke all on function public.zad_shein_picks(int) from public, anon;
grant execute on function public.zad_shein_picks(int) to authenticated, service_role;
