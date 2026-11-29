-- إعداد أفلييت SHEIN (المالك). مش ميجريشن ومابيتشغّلش لوحده: انسخ، حط قيمك، وشغّله بـservice_role (SQL editor) بعد
-- ما ميجريشن 20261129170000_shein_affiliate_config تتطبّق. مفيش أي قيمة حقيقية هنا، ومفيش أسماء بارامترات SHEIN مخترعة:
-- القالب بتاعك أنت من لوحة الأفلييت.
--
-- القالب: لازم يبدأ بـhttps:// ويحتوي {url} (رابط المنتج أو البحث على shein.com، بيتشفّر لوحده) و/أو {store_code}.
-- مثال على الشكل بس (host وباراميترات وهمية): https://aff.example/go?c={store_code}&u={url}
-- القيمة REPLACE_ME = لسه ما اتظبطتش: ماحدش بياخد لينك ناقص (البار بيطلّع المنتج بس لو فيه لينك كامل).
-- أولوية اللينك في البار: onelink المنتج، ثم onelink لوحة zad_affiliate_offers، ثم اللينك المركّب من هنا.
-- بلد العميل ليه صف مظبوط؟ بيستعمله. مفيش؟ صف ALL.

-- مصر
update public.zad_shein_affiliate_config set
  -- >>> حط كودك هنا (EG)
  store_code = 'REPLACE_ME',
  -- >>> حط القالب هنا (EG)
  link_template = 'REPLACE_ME',
  is_active = true, updated_at = now()
where country = 'EG';

-- السعودية
update public.zad_shein_affiliate_config set
  -- >>> حط كودك هنا (SA)
  store_code = 'REPLACE_ME',
  -- >>> حط القالب هنا (SA)
  link_template = 'REPLACE_ME',
  is_active = true, updated_at = now()
where country = 'SA';

-- باقي الدول (ALL)
update public.zad_shein_affiliate_config set
  -- >>> حط كودك هنا (ALL)
  store_code = 'REPLACE_ME',
  -- >>> حط القالب هنا (ALL)
  link_template = 'REPLACE_ME',
  is_active = true, updated_at = now()
where country = 'ALL';

-- دولة تانية (FR مثلاً): insert بدل update.
-- insert into public.zad_shein_affiliate_config (country, store_code, link_template)
-- values ('FR', 'REPLACE_ME', 'REPLACE_ME')
-- on conflict (country) do update set store_code = excluded.store_code, link_template = excluded.link_template, updated_at = now();

-- ---------------------------------------------------------------------------------------------------------------------
-- نفس الشغل بـcurl (بدل SQL) — مفتاح service role بس. SERVICE_ROLE_KEY و<project-ref> بتوعك.
--
-- set_config (قالب تركيب تلقائي لدولة):
--   curl -sS -X POST "https://<project-ref>.supabase.co/functions/v1/shein-link-converter" \
--     -H "Authorization: Bearer $SERVICE_ROLE_KEY" -H "content-type: application/json" \
--     -d '{"action":"set_config","config":{"country":"EG","store_code":"<حط كودك هنا>","link_template":"<حط القالب هنا، فيه {url} و/أو {store_code}>"}}'
--   (كرّرها بـ"country":"SA" وبـ"country":"ALL"؛ الرد {"ok":true,"country":"EG"} أو سبب الرفض 422.)
--
-- save (onelink من لوحة SHEIN كعرض؛ بيتأكد إن صفحته شايلة koc_id بتاعك). target_countries أي دولة أو "ALL":
--   curl -sS -X POST "https://<project-ref>.supabase.co/functions/v1/shein-link-converter" \
--     -H "Authorization: Bearer $SERVICE_ROLE_KEY" -H "content-type: application/json" \
--     -d '{"action":"save","offer":{"title":"لوحة مصر","url":"https://onelink.shein.com/<حط لينك اللوحة هنا>","target_countries":["EG"]}}'
--   (نفسه بـ["SA"] وبـ["ALL"] للينك العالمي.)
