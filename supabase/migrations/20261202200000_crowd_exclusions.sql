-- E32-1 «ذكاء الجماعة» — مين وإيه برا التجميع (مواصفة المالك ٢٠٢٦-١٢-٠٢). السيرفر بس.
--
--   * القاصر (zad_is_minor_user) واللي قفل المشاركة: بياناتهم مابتدخلش أي رقم مجمّع. الإيقاف بيسري من أول
--     قراية/تشغيلة بعده. المشاركة مفتوحة افتراضياً (زي النهارده)، ومفيش بيانات بتتمسح.
--   * الصحة والأدوية (zad_is_health_item): البلاغ مابيتكتبش في price_index، والقديم مابيتقريش، ومابيطلعش
--     في ترند ولا محل ولا تقرير.
--   * كل قراية جماعية من price_index بقت من zad_crowd_price_index. قراية البيت لأسعاره هو (RLS، restock) زي ما هي.
--   * ولا حد من حدود البيوت (٢ و٣ و٥ و٢٠) اتغير.
--
-- ترتيب النشر: المايجريشن قبل الدوال (الدوال بتقرا zad_crowd_price_index).
-- التعديل على نص الدوال الحي (نفس أسلوب 20261011260000): لو الشكل مش المتوقع المايجريشن بتقف.

-- ── مفتاح الإيقاف ────────────────────────────────────────────────────────────
-- صف = قافل المشاركة. مفيش صف = مفتوحة. مفيش صلاحيات للعملاء: القراية والكتابة من الدالتين تحت بس.
create table if not exists public.zad_crowd_optouts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  opted_out_at timestamptz not null default now()
);
alter table public.zad_crowd_optouts enable row level security;
revoke all on table public.zad_crowd_optouts from public, anon, authenticated;
grant all on table public.zad_crowd_optouts to service_role;

create or replace function public.zad_crowd_sharing()
returns boolean language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  return not exists (select 1 from public.zad_crowd_optouts o where o.user_id = auth.uid());
end;
$$;
revoke all on function public.zad_crowd_sharing() from public, anon;
grant execute on function public.zad_crowd_sharing() to authenticated;

create or replace function public.zad_set_crowd_sharing(p_on boolean)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_on is null then
    raise exception 'p_on is required' using errcode = '22004';
  end if;
  if p_on then
    delete from public.zad_crowd_optouts where user_id = auth.uid();
  else
    insert into public.zad_crowd_optouts (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  end if;
  return p_on;
end;
$$;
revoke all on function public.zad_set_crowd_sharing(boolean) from public, anon;
grant execute on function public.zad_set_crowd_sharing(boolean) to authenticated;

-- ── مين وإيه ────────────────────────────────────────────────────────────────
-- p_who مش p_user: داخلية للسيرفر ودوال التجميع.
create or replace function public.zad_crowd_allowed(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_who is not null
     and not public.zad_is_minor_user(p_who)
     and not exists (select 1 from public.zad_crowd_optouts o where o.user_id = p_who);
$$;
revoke all on function public.zad_crowd_allowed(uuid) from public, anon, authenticated;
grant execute on function public.zad_crowd_allowed(uuid) to service_role;

-- نص للمقارنة: حروف صغيرة، من غير تشكيل، أ/إ/آ = ا، ة = ه، ى = ي، وعلامات الترقيم مسافات، ومسافة في الطرفين.
create or replace function public.zad_health_text(p_text text)
returns text language sql immutable set search_path = public, pg_temp as $$
  select ' ' || btrim(regexp_replace(
    translate(regexp_replace(lower(coalesce(p_text, '')), '[ًٌٍَُِّْـ]', '', 'g'), 'أإآةى', 'اااهي'),
    '[[:space:][:punct:]،؛؟]+', ' ', 'g')) || ' ';
$$;
revoke all on function public.zad_health_text(text) from public, anon, authenticated;
grant execute on function public.zad_health_text(text) to service_role;

-- صحة أو دوا؟ بالفئة، أو اسم الصنف (كلمات كاملة: «دواجن» مش «دوا»)، أو جرعة (mg/مجم)، أو محل صيدلية، أو
-- اسم دوا حد سأل عن سعره (zad_medicine_prices). الشك = برا التجميع.
create or replace function public.zad_is_health_item(p_name text, p_category text default null, p_store text default null)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_health_text(p_category) ~
           ' ((ال)?(صحه|دوا|دواء|ادويه|صيدليه|صيدليات|علاج|طبي|طبيه)|health|medicine|medicines|medication|medical|pharmacy|pharma|drugs|saglik|sağlık|ilac|ilaç) '
      or public.zad_health_text(p_name) ~
           ' (و|ب|ل)?(ال)?(دوا|دواء|ادويه|صيدليه|انسولين|فيتامين|فيتامينات|مسكن|مرهم|امبول|امبولات|تحاميل|لبوس|بنادول|باراسيتامول|اسبرين|بروفين|كحه) '
      or public.zad_health_text(p_name) ~
           ' (مضاد حيوي|قطره (عين|للعين|انف|للانف|اذن)|شرايط سكر|(جهاز|قياس) (سكر|ضغط)) '
      or public.zad_health_text(p_name) ~
           ' (medicine|medicines|medication|drug|drugs|insulin|antibiotic|antibiotics|vitamin|vitamins|ointment|paracetamol|panadol|ibuprofen|aspirin|cough syrup|ilac|ilaç) '
      or lower(coalesce(p_name, '')) ~ '[0-9٠-٩] ?(mg|mcg|ملغ|ملغم|مجم|ملجم)($|[^a-zء-ي])'
      or public.zad_health_text(p_store) ~
           ' ((ال)?(صيدليه|صيدليات|صيدلي|دواء|عزبي|نهدي)|pharmacy|pharmacies|pharmacie|pharma|eczane|eczanesi|nahdi) '
      or (public.zad_health_text(p_name) <> '  ' and exists (
            select 1 from public.zad_medicine_prices m
             where public.zad_health_text(m.name) = public.zad_health_text(p_name)));
$$;
revoke all on function public.zad_is_health_item(text, text, text) from public, anon, authenticated;
grant execute on function public.zad_is_health_item(text, text, text) to service_role;

-- ── الباب الوحيد للقراية الجماعية من الأسعار ─────────────────────────────────
-- صف من غير صاحب: أسعار الـAPIs (مش بيت) بتفضل، وبلاغ عميل صاحبه اتمسح (crowdsource) مابيتقريش.
create or replace view public.zad_crowd_price_index
with (security_invoker = true) as
  select p.id, p.item_name, p.item_category, p.price, p.currency, p.user_id, p.location, p.source,
         p."timestamp", p.store_name, p.client_report_id
    from public.price_index p
   where (case when p.user_id is null then p.source is distinct from 'crowdsource'
               else public.zad_crowd_allowed(p.user_id) end)
     and not public.zad_is_health_item(p.item_name, p.item_category, p.store_name);
revoke all on public.zad_crowd_price_index from public, anon, authenticated;
grant select on public.zad_crowd_price_index to service_role;

-- ── تعديل الدوال الحية ───────────────────────────────────────────────────────
create or replace function pg_temp.zad_patch(p_fn text, p_pattern text, p_replacement text, p_hits int default 1)
returns void language plpgsql as $$
declare
  v_def text := pg_get_functiondef(p_fn::regprocedure);
  v_found int := regexp_count(v_def, p_pattern);
begin
  -- p_hits = 0: «واحدة على الأقل».
  if (p_hits = 0 and v_found < 1) or (p_hits > 0 and v_found <> p_hits) then
    raise exception 'crowd exclusions: % has % matches of «%», expected %', p_fn, v_found, p_pattern, p_hits;
  end if;
  execute regexp_replace(v_def, p_pattern, p_replacement, 'g');
end;
$$;

-- الكتابة: صحة/دوا مابيدخلش price_index من أي باب (التطبيق، البوت، الفاتورة).
select pg_temp.zad_patch(
  'private.zad_report_price_impl(uuid, uuid, text, numeric, text, text, text, text)',
  'v_key := lower\(v_item\);',
  'if public.zad_is_health_item(v_item, v_category, v_store) then
    return jsonb_build_object(''ok'', false, ''reason'', ''private_category'');
  end if;

  v_key := lower(v_item);');

-- أرخص الأسعار (التطبيق وقناة تليجرام) ولوحة المبلّغين.
select pg_temp.zad_patch('public.zad_cheapest_prices(text, text, integer, integer)',
  'public\.price_index\M', 'public.zad_crowd_price_index');
select pg_temp.zad_patch('public.zad_price_leaderboard(text, integer)',
  'public\.price_index\M', 'public.zad_crowd_price_index');
-- «أرخص سعر متسجّل» في «هيخلص إمتى؟».
select pg_temp.zad_patch('public._agent_predicted_shortage_for_user(uuid)',
  'public\.price_index\M', 'public.zad_crowd_price_index', 0);

-- ترندات المنطقة: الأسعار + قايمة الشرا.
select pg_temp.zad_patch('public._zad_area_trends(text, integer, integer)',
  'public\.price_index\M', 'public.zad_crowd_price_index');
select pg_temp.zad_patch('public._zad_area_trends(text, integer, integer)',
  'where upper\(btrim\(u\.country\)\) = upper\(btrim\(p_country\)\)',
  'where upper(btrim(u.country)) = upper(btrim(p_country)) and public.zad_crowd_allowed(u.id)');
select pg_temp.zad_patch('public._zad_area_trends(text, integer, integer)',
  'where s\.created_at >', 'where not public.zad_is_health_item(s.item_name) and s.created_at >');

-- عروض الفواتير (zad_deals): التشغيلة الجاية بتمسح اللي مابقاش مؤهل.
select pg_temp.zad_patch('public.zad_deals_from_receipts()',
  'public\.price_index\M', 'public.zad_crowd_price_index');

-- محلات البحث عن العروض (فواتير + بنك + مدن). zad_deal_search_targets بتنادي دي.
select pg_temp.zad_patch('public.zad_deal_source_targets(integer, text)',
  'public\.price_index\M', 'public.zad_crowd_price_index');
select pg_temp.zad_patch('public.zad_deal_source_targets(integer, text)',
  'from public\.zad_users u\s*\)', 'from public.zad_users u where public.zad_crowd_allowed(u.id)
  )');
select pg_temp.zad_patch('public.zad_deal_source_targets(integer, text)',
  'where t\.txn_kind = ''expense''',
  'where not public.zad_is_health_item(null, t.category) and t.txn_kind = ''expense''');
select pg_temp.zad_patch('public.zad_deal_source_targets(integer, text)',
  'where r\.country ~', 'where not public.zad_is_health_item(null, null, r.store) and r.country ~');

-- إشارات الترند (التشغيلة الجاية)، وقراية القفزات المتسجّلة (صنف صحي مابيطلعش حتى لو اتسجّل قبل كده).
select pg_temp.zad_patch('public.zad_trend_signals(date, integer)',
  'where e\.kind = ''shopping\.added''',
  'where public.zad_crowd_allowed(e.user_id)
       and not public.zad_is_health_item(e.payload ->> ''item_name'', e.payload ->> ''category'')
       and e.kind = ''shopping.added''');
select pg_temp.zad_patch('public.zad_trend_surges_read(date, integer)',
  'and s\.houses >= 5', 'and s.houses >= 5 and not public.zad_is_health_item(s.item_key)');
select pg_temp.zad_patch('public.zad_chef_trend_items(integer)',
  'and s\.houses >= 5', 'and s.houses >= 5 and not public.zad_is_health_item(s.item_key)');

-- رسوم التوصيل: من غير user_id، بس home_key = هاش العميل (zad-core-intelligence recordDeliveryFee).
select pg_temp.zad_patch('public.zad_delivery_fees_typical(text)',
  'where f\.country = upper\(p_country\)',
  'where not exists (
           select 1 from public.zad_users u
            where f.home_key = left(encode(sha256(convert_to(''delivery-fee:'' || u.id::text, ''UTF8'')), ''hex''), 32)
              and not public.zad_crowd_allowed(u.id))
     and f.country = upper(p_country)');

-- تقرير المؤسس: أرقام السوق المجمّعة بس (أرقام استخدام التطبيق مش تجميع سوق).
select pg_temp.zad_patch('public.zad_founder_report(timestamptz)',
  's\.user_id <> c_probe',
  's.user_id <> c_probe and public.zad_crowd_allowed(s.user_id) and not public.zad_is_health_item(s.item_name)');
select pg_temp.zad_patch('public.zad_founder_market(timestamptz)',
  's\.user_id <> c_probe',
  's.user_id <> c_probe and public.zad_crowd_allowed(s.user_id) and not public.zad_is_health_item(s.item_name)');
select pg_temp.zad_patch('public.zad_founder_market(timestamptz)',
  'b\.user_id <> c_probe',
  'b.user_id <> c_probe and public.zad_crowd_allowed(b.user_id) and not public.zad_is_health_item(x ->> ''item'')');
select pg_temp.zad_patch('public.zad_founder_market(timestamptz)',
  't\.user_id <> c_probe',
  't.user_id <> c_probe and public.zad_crowd_allowed(t.user_id) and not public.zad_is_health_item(null, t.category, t.merchant_name)');

drop function pg_temp.zad_patch(text, text, text, int);
