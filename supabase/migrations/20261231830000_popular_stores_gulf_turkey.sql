-- بند ٥٢ (جزء ٢): متاجر مشهورة لباقي الخليج (AE, KW, QA, BH, OM) وتركيا (TR). نفس جداول 20261231820000.
-- صفحات رئيسية عادية بدومينات متأكدين منها بس، من غير أي باراميتر عمولة. الخروج بيعدّي على commissionUrl (السيرفر والتطبيق).
-- مش متضاف (مش متأكدين من الدومين أو من وجود الخدمة في البلد): أمازون وNoon في الكويت/قطر/البحرين/عُمان، كارفور الكويت وقطر،
-- لولو الكويت وقطر، هنقرستيشن خارج السعودية.

do $$
declare t text; c text;
begin
  foreach t in array array['zad_popular_stores', 'zad_trending_pages'] loop
    for c in select conname from pg_constraint
              where conrelid = ('public.' || t)::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%country%'
    loop
      execute format('alter table public.%I drop constraint %I', t, c);
    end loop;
    execute format(
      'alter table public.%I add constraint %I check (country in (''EG'', ''SA'', ''AE'', ''KW'', ''QA'', ''BH'', ''OM'', ''TR''))',
      t, t || '_country_check');
  end loop;
end $$;

insert into public.zad_popular_stores (country, store_key, name, url, category, affiliate_network, rank) values
  ('SA', 'jarir', 'Jarir', 'https://www.jarir.com/', 'electronics', null, 5),
  ('SA', 'extra', 'Extra', 'https://www.extra.com/', 'electronics', null, 6),
  ('SA', 'hungerstation', 'HungerStation', 'https://hungerstation.com/', 'food', null, 7),
  ('AE', 'amazon', 'Amazon', 'https://www.amazon.ae/', 'general', null, 1),
  ('AE', 'noon', 'Noon', 'https://www.noon.com/uae-en/', 'general', null, 2),
  ('AE', 'shein', 'SHEIN', 'https://www.shein.com/', 'fashion_home', 'shein', 3),
  ('AE', 'carrefour', 'Carrefour', 'https://www.carrefouruae.com/', 'grocery', null, 4),
  ('AE', 'lulu', 'Lulu', 'https://www.luluhypermarket.com/', 'grocery', null, 5),
  ('AE', 'sharaf_dg', 'Sharaf DG', 'https://uae.sharafdg.com/', 'electronics', null, 6),
  ('AE', 'talabat', 'Talabat', 'https://www.talabat.com/uae', 'food', null, 7),
  ('KW', 'xcite', 'Xcite', 'https://www.xcite.com/', 'electronics', null, 1),
  ('KW', 'talabat', 'Talabat', 'https://www.talabat.com/kuwait', 'food', null, 2),
  ('QA', 'talabat', 'Talabat', 'https://www.talabat.com/qatar', 'food', null, 1),
  ('BH', 'talabat', 'Talabat', 'https://www.talabat.com/bahrain', 'food', null, 1),
  ('OM', 'talabat', 'Talabat', 'https://www.talabat.com/oman', 'food', null, 1),
  ('TR', 'amazon', 'Amazon', 'https://www.amazon.com.tr/', 'general', null, 1),
  ('TR', 'trendyol', 'Trendyol', 'https://www.trendyol.com/', 'fashion_home', null, 2),
  ('TR', 'hepsiburada', 'Hepsiburada', 'https://www.hepsiburada.com/', 'general', null, 3),
  ('TR', 'n11', 'N11', 'https://www.n11.com/', 'general', null, 4),
  ('TR', 'migros', 'Migros', 'https://www.migros.com.tr/', 'grocery', null, 5),
  ('TR', 'getir', 'Getir', 'https://getir.com/', 'grocery', null, 6)
on conflict (country, store_key) do nothing;
