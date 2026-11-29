-- تركيب لينك الأفلييت تلقائياً (طلب المالك ٢٩/١١): مفيش API رسمي لأفلييت SHEIN، والمالك بيدّي كود متجره وقالب اللينك بنفسه.
-- zad_shein_affiliate_config: صف لكل دولة (ISO) أو ALL، service_role بس (مفيش قراية للعميل). القالب فيه {url} (رابط المنتج
-- أو البحث على shein.com، بيتشفّر) و{store_code}. مفيش أسماء بارامترات مخترعة: القالب بييجي من المالك. القيمة REPLACE_ME = لسه
-- ما اتظبطتش، والدالة ماترجّعش لينك ناقص.
-- shein_affiliate_url(country, raw_url): صف بلد العميل لو متظبط، وإلا صف ALL، وإلا NULL.
-- zad_shein_picks_for: onelink (المنتج ثم عرض اللوحة) أولاً، وبعده اللينك المركّب من raw_url المنتج.

create table if not exists public.zad_shein_affiliate_config (
  country text primary key check (country ~ '^([A-Z]{2}|ALL)$'),
  store_code text not null check (char_length(store_code) between 1 and 60),
  link_template text not null check (link_template = 'REPLACE_ME'
    or (link_template ~ '^https://[^\s{}]+' and char_length(link_template) <= 500
        and link_template ~ '\{(url|store_code)\}'
        and regexp_replace(link_template, '\{(url|store_code)\}', '', 'g') !~ '[{}]')),
  is_active boolean not null default true,
  updated_at timestamptz not null default now()
);
alter table public.zad_shein_affiliate_config enable row level security;
revoke all on public.zad_shein_affiliate_config from anon, authenticated;
grant all on public.zad_shein_affiliate_config to service_role;

-- placeholders only: the owner fills the real values (shein-link-converter action set_config, or supabase/seeds/shein_affiliate_setup.sql)
insert into public.zad_shein_affiliate_config (country, store_code, link_template)
values ('EG', 'REPLACE_ME', 'REPLACE_ME'), ('SA', 'REPLACE_ME', 'REPLACE_ME'), ('ALL', 'REPLACE_ME', 'REPLACE_ME')
on conflict (country) do nothing;

alter table public.zad_shein_products add column if not exists raw_url text
  check (raw_url is null or raw_url ~ '^https://([a-z0-9-]+\.)*shein\.com/');

create or replace function public._shein_urlencode(p_text text)
returns text language plpgsql immutable set search_path = pg_catalog as $f$
declare b bytea := convert_to(coalesce(p_text, ''), 'UTF8'); o text := ''; i int; c int;
begin
  for i in 0 .. length(b) - 1 loop
    c := get_byte(b, i);
    if (c between 48 and 57) or (c between 65 and 90) or (c between 97 and 122) or c in (45, 46, 95, 126) then
      o := o || chr(c);
    else
      o := o || '%' || upper(lpad(to_hex(c), 2, '0'));
    end if;
  end loop;
  return o;
end $f$;

create or replace function public.shein_affiliate_url(p_country text, p_raw_url text)
returns text language plpgsql stable security definer set search_path = public, pg_temp as $f$
declare v_cc text := upper(btrim(coalesce(p_country, ''))); v_tpl text; v_code text; v_out text;
begin
  if p_raw_url is null or char_length(p_raw_url) > 1000
     or p_raw_url !~ '^https://([a-z0-9-]+\.)*shein\.com/' or p_raw_url ~ '\s' then
    return null;
  end if;
  select c.link_template, c.store_code into v_tpl, v_code
  from public.zad_shein_affiliate_config c
  where c.is_active and c.country in (v_cc, 'ALL')
    and c.link_template not ilike '%REPLACE_ME%' and c.store_code not ilike '%REPLACE_ME%'
  order by (c.country = v_cc) desc limit 1;
  if v_tpl is null then return null; end if;
  v_out := replace(replace(v_tpl, '{store_code}', v_code), '{url}', public._shein_urlencode(p_raw_url));
  if v_out !~ '^https://[^\s{}]+$' then return null; end if;
  return v_out;
end $f$;

revoke all on function public._shein_urlencode(text) from public, anon, authenticated;
revoke all on function public.shein_affiliate_url(text, text) from public, anon, authenticated;
grant execute on function public._shein_urlencode(text) to service_role;
grant execute on function public.shein_affiliate_url(text, text) to service_role;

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
      order by (v_country = any (ao.target_countries)) desc, ('ALL' = any (ao.target_countries)) desc, ao.created_at desc limit 1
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
