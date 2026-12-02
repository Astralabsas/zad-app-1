-- صفحة العروض في التطبيق كانت بتعدّي بوابة العرض القديم (E31-هـ): zad_my_deals() بتقرا zad_deals على طول،
-- فصف «بطاطس زنجر – كنتاكي» من arabicmenu.net (بحث، من غير تاريخ صلاحية) كان لسه بيظهر. الدوال تحت نسخة SQL من
-- `acceptStoredDeal` في supabase/functions/_shared/dealFreshness.ts بالحرف — أي تغيير هناك محتاج مايجريشن هنا
-- (_shared/dealFreshnessSql_test.ts بيقع لو قوايم الدومينات أو أنواع المصدر اختلفت). مفيش أي بيانات بتتمسح.

-- OFFER_LINK_DOMAINS (zad-brain/notificationOffers.ts) + STORE_DOMAINS (_shared/dealFreshness.ts).
create or replace function public.zad_deal_trusted_domains()
returns text[]
language sql
immutable
set search_path = public
as $$
  select array[
    'amazon.eg', 'amazon.sa', 'amazon.ae', 'amazon.com', 'noon.com', 'talabat.com', 'hungerstation.com', 'jahez.net',
    'careem.com', 'mrsool.co', 'elmenus.com', 'breadfast.com', 'instashop.com', 'luluhypermarket.com',
    'nahdionline.com', 'shein.com', 'namshi.com', 'temu.com', 'aliexpress.com', 'jumia.com.eg', 'deliveroo.ae',
    'ubereats.com', 'ikea.com', 'extra.com', 'xcite.com', 'sharafdg.com', 'btech.com',
    'carrefouregypt.com', 'carrefourksa.com', 'spinneys-egypt.com', 'danube.sa', 'seoudisupermarket.com',
    'ananinja.com', 'ninja.sa', 'keeta.com', 'mykeeta.com', 'toyou.io', 'panda.com.sa', 'tamimimarkets.com', 'kazyon.com', 'jarir.com'
  ]
$$;

-- https من غير يوزر ولا بورت غير ٤٤٣، والمضيف دومين من القايمة أو فرعي منه.
create or replace function public.zad_deal_trusted_url(p_url text)
returns boolean
language sql
immutable
set search_path = public
as $$
  select exists (
    select 1
      from (select regexp_replace(substring(lower(p_url) from '^https://([^/?#\\]*)'), ':(443)?$', '') as host) h
      cross join unnest(public.zad_deal_trusted_domains()) d
     where h.host ~ '^[a-z0-9._-]+$'
       and (h.host = d or right(h.host, length(d) + 1) = '.' || d)
  )
$$;

-- مسار الرابط بس (من غير query)، مفكوك من ترميز %؛ لو الترميز مكسور بيرجع زي ما هو (decodeURIComponent).
create or replace function public.zad_deal_url_path(p_url text)
returns text
language plpgsql
immutable
set search_path = public
as $$
declare
  v_path text := coalesce(substring(p_url from '^[A-Za-z][A-Za-z0-9+.-]*://[^/?#\\]*([^?#]*)'), '');
  v_bytes bytea := ''::bytea;
  v_hex text;
  i int := 1;
  v_encoded text;
begin
  -- المسار زي ما URL.pathname بيكتبه لو الفك فشل: الحروف غير اللاتيني والمسافة مترمّزة (ومش بتتقري سنة).
  v_encoded := regexp_replace(v_path, '[^!-~]|["<>`{}]', '%A0', 'g');
  if strpos(v_path, '%') = 0 then
    return v_path;
  end if;
  while i <= length(v_path) loop
    if substr(v_path, i, 1) = '%' then
      v_hex := substr(v_path, i + 1, 2);
      if v_hex !~ '^[0-9A-Fa-f]{2}$' then
        return v_encoded;
      end if;
      v_bytes := v_bytes || decode(v_hex, 'hex');
      i := i + 3;
    else
      v_bytes := v_bytes || convert_to(substr(v_path, i, 1), 'UTF8');
      i := i + 1;
    end if;
  end loop;
  return convert_from(v_bytes, 'UTF8');
exception when character_not_in_repertoire or untranslatable_character then
  return v_encoded;
end;
$$;

-- namesOldYear: سنة من ٢٠١٠ لحد السنة اللي فاتت، مش سعر ولا وزن. Postgres مافيهوش lookbehind، فالمواضع بتتلف واحد واحد.
-- حروف \p{L} هنا [[:alpha:]] ومعاها الحروف العربي صراحة عشان مايعتمدش على locale القاعدة.
create or replace function public.zad_deal_names_old_year(p_text text, p_year int)
returns boolean
language plpgsql
immutable
set search_path = public
as $$
declare
  -- الأرقام العربي والفارسي لاتيني، والمسافة غير المنكسرة مسافة (\s في JavaScript بتعدّها).
  t text := translate(coalesce(p_text, ''), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹' || chr(160) || chr(8239),
                      '01234567890123456789  ');
  v_year int;
begin
  if t !~ '20[0-9][0-9]' then
    return false;
  end if;
  for i in 1 .. length(t) - 3 loop
    continue when substr(t, i, 4) !~ '^20[0-9][0-9]$';
    continue when i > 1 and substr(t, i - 1, 1) ~* '[0-9a-z]';
    continue when substr(t, i + 4) ~* '^([0-9a-z]|[.,][0-9])';
    v_year := substr(t, i, 4)::int;
    continue when v_year < 2010 or v_year >= p_year;
    -- PRICE_AFTER
    continue when substr(t, i + 4) ~* '^\s*(جنيه|جنيها|ج\.م|ج(?![[:alpha:]ء-يٱ-ۓ])|ريال|ر\.س|درهم|دينار|جرام|جم(?![[:alpha:]ء-يٱ-ۓ])|مل(?![[:alpha:]ء-يٱ-ۓ])|وات|(egp|sar|aed|qar|kwd|le|sr|ml|mah|kcal|g|w)(?![a-z])|l\.e|﷼|⃁)';
    -- PRICE_BEFORE
    continue when substr(t, 1, i - 1) ~* '((^|[^a-z])(egp|sar|aed|qar|kwd|le|sr|price)|ر\.س|ج\.م|﷼|⃁|(^|[^[:alpha:]ء-يٱ-ۓ])(بسعر|السعر|سعره|بـ))\s*[:：]?\s*$';
    return true;
  end loop;
  return false;
end;
$$;

-- acceptStoredDeal: سنة قديمة في اسم الصنف (أو في المسار لمصدر مش موثوق) = لأ؛ valid_until بيحكم لو موجود (بيوم UTC)؛
-- من غيره لازم نوع مصدر موثوق أو دومين معروف.
create or replace function public.zad_deal_fresh(
  p_item_name text, p_source_kind text, p_source_url text, p_valid_until timestamptz, p_now timestamptz default now())
returns boolean
language sql
stable
set search_path = public
as $$
  select case
           when public.zad_deal_names_old_year(p_item_name, k.year) then false
           when not k.official
            and public.zad_deal_names_old_year(public.zad_deal_url_path(p_source_url), k.year) then false
           when p_valid_until is not null
             then (p_valid_until at time zone 'UTC')::date >= (p_now at time zone 'UTC')::date
           else k.official or public.zad_deal_trusted_url(p_source_url)
         end
    from (select extract(year from p_now at time zone 'UTC')::int as year,
                 -- TRUSTED_KINDS
                 coalesce(p_source_kind in ('flyer', 'partner', 'receipt', 'email', 'instagram'), false) as official) k
$$;

-- للسيرفر ولـzad_my_deals() (security definer) بس.
revoke all on function public.zad_deal_trusted_domains() from public, anon, authenticated;
revoke all on function public.zad_deal_trusted_url(text) from public, anon, authenticated;
revoke all on function public.zad_deal_url_path(text) from public, anon, authenticated;
revoke all on function public.zad_deal_names_old_year(text, int) from public, anon, authenticated;
revoke all on function public.zad_deal_fresh(text, text, text, timestamptz, timestamptz) from public, anon, authenticated;
grant execute on function public.zad_deal_trusted_domains() to service_role;
grant execute on function public.zad_deal_trusted_url(text) to service_role;
grant execute on function public.zad_deal_url_path(text) to service_role;
grant execute on function public.zad_deal_names_old_year(text, int) to service_role;
grant execute on function public.zad_deal_fresh(text, text, text, timestamptz, timestamptz) to service_role;

-- نفس تعريف 20261106101700 ومعاه سطر البوابة بس (قبل الـlimit).
create or replace function public.zad_my_deals()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_country text;
  v_paused text[];
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  select case
           when upper(coalesce(u.travel_country, '')) ~ '^[A-Z]{2}$'
            and upper(u.travel_country) <> upper(coalesce(u.country, ''))
            and u.travel_since is not null
            and u.travel_since <= now()
            and u.travel_since > now() - interval '45 days'
           then upper(u.travel_country)
           else upper(nullif(btrim(u.country), ''))
         end
    into v_country
    from public.zad_users u
   where u.id = v_uid;

  if v_country is null or v_country !~ '^[A-Z]{2}$' then
    return jsonb_build_object('country', null, 'deals', '[]'::jsonb, 'codes', '[]'::jsonb);
  end if;

  select coalesce(array_agg(p.source_kind), '{}') into v_paused from public.zad_deal_paused_sources(14) p;

  return jsonb_build_object(
    'country', v_country,
    'deals', coalesce((
      select jsonb_agg(to_jsonb(d) order by d.saving desc nulls last, d.found_at desc)
        from (
          select z.store, z.city, z.item_name, z.price, z.price_before, z.currency, z.deal_kind, z.source_kind,
                 z.source_url, z.valid_until, z.found_at, pv.image as preview_image,
                 case when z.price_before > z.price
                      then round((z.price_before - z.price) / z.price_before * 100) end as saving
            from public.zad_deals z
            left join public.zad_page_previews pv on pv.url = z.source_url
           where z.country = v_country
             and z.expires_at > now()
             and not (z.source_kind = any (v_paused))
             and public.zad_deal_fresh(z.item_name, z.source_kind, z.source_url, z.valid_until)
           order by z.found_at desc
           limit 120
        ) d
    ), '[]'::jsonb),
    'codes', coalesce((
      select jsonb_agg(to_jsonb(c) order by c.found_at desc)
        from (
          select k.store, k.code, k.discount_percent, k.discount_amount, k.currency, k.min_order, k.valid_until,
                 k.source_kind, k.source_url, k.found_at
            from public.zad_deal_codes k
           where k.country = v_country
             and k.expires_at > now()
           order by k.found_at desc
           limit 40
        ) c
    ), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.zad_my_deals() from public, anon;
grant execute on function public.zad_my_deals() to authenticated;
