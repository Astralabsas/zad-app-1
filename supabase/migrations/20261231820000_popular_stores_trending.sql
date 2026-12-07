-- بند ٥٢: متاجر مشهورة وصفحات رائجة لمصر والسعودية. مفيش بيانات مستخدم ولا جدول لكل مستخدم.
-- القراية للمسجّلين (الصفوف الشغالة بس)، والكتابة service_role بس (الكرون الأسبوعي zad-trending-pages والمالك).
-- لينك الخروج من zad_popular_stores.url مايتبعتش للعميل غير بعد _shared/commissionLinks.ts (commissionUrl): أمازون بتاج
-- المالك، وSHEIN بلينك لوحة من zad_affiliate_offers (affiliate_network = 'shein')، والباقي الصفحة الرئيسية زي ما هي.
-- مفيش أي باراميتر عمولة هنا.

create table if not exists public.zad_popular_stores (
  id uuid primary key default gen_random_uuid(),
  country text not null check (country in ('EG', 'SA')),
  store_key text not null check (store_key ~ '^[a-z0-9_]{2,40}$'),
  name text not null check (char_length(name) between 1 and 60),
  url text not null check (url ~ '^https://[a-z0-9.-]+\.[a-z]{2,}(/[^\s?#]*)?$'),
  category text not null default 'general'
    check (category in ('general', 'grocery', 'food', 'fashion_home', 'electronics', 'beauty')),
  -- 'shein': اللينك الفعلي من zad_affiliate_offers.
  affiliate_network text check (affiliate_network is null or affiliate_network = 'shein'),
  rank int not null default 100 check (rank >= 0),
  is_active boolean not null default true,
  updated_at timestamptz not null default now(),
  unique (country, store_key)
);

create table if not exists public.zad_trending_pages (
  id uuid primary key default gen_random_uuid(),
  country text not null check (country in ('EG', 'SA')),
  source text not null check (source in ('tiktok', 'instagram', 'manual')),
  kind text not null check (kind in ('hashtag', 'profile')),
  -- اسم الهاشتاج أو الحساب العام من غير # أو @. مفيش بيانات أفراد.
  handle text not null check (handle ~ '^[^\s#@/]{2,60}$'),
  name text not null check (char_length(name) between 1 and 80),
  url text not null check (url ~ '^https://'),
  -- وسم عام بيطابقه القارئ مع ذوق العميل (_shared/popularStores.ts). مفيش بيانات عميل هنا.
  category text not null default 'general'
    check (category in ('general', 'grocery', 'food', 'fashion_home', 'electronics', 'beauty')),
  rank int not null default 100 check (rank >= 0),
  score numeric not null default 0 check (score >= 0),
  -- ربط اختياري بعرض أفلييت فعلي لو الصفحة بتاعة متجر.
  affiliate_offer_id uuid references public.zad_affiliate_offers (id) on delete set null,
  is_active boolean not null default true,
  updated_at timestamptz not null default now(),
  unique (country, source, kind, handle)
);

create index if not exists zad_popular_stores_country_idx on public.zad_popular_stores (country, rank) where is_active;
create index if not exists zad_trending_pages_country_idx on public.zad_trending_pages (country, rank) where is_active;

alter table public.zad_popular_stores enable row level security;
alter table public.zad_trending_pages enable row level security;
drop policy if exists zad_popular_stores_read on public.zad_popular_stores;
create policy zad_popular_stores_read on public.zad_popular_stores for select to authenticated using (is_active);
drop policy if exists zad_trending_pages_read on public.zad_trending_pages;
create policy zad_trending_pages_read on public.zad_trending_pages for select to authenticated using (is_active);

revoke all on public.zad_popular_stores, public.zad_trending_pages from anon, authenticated;
grant select on public.zad_popular_stores, public.zad_trending_pages to authenticated;
grant all on public.zad_popular_stores, public.zad_trending_pages to service_role;

-- الصفحات الرئيسية العادية بس. أمازون بيتاج من commissionUrl، وSHEIN من لينكات اللوحة، وتالابات مصر بس (مش شغال في السعودية).
insert into public.zad_popular_stores (country, store_key, name, url, category, affiliate_network, rank) values
  ('EG', 'amazon', 'Amazon', 'https://www.amazon.eg/', 'general', null, 1),
  ('EG', 'noon', 'Noon', 'https://www.noon.com/egypt-en/', 'general', null, 2),
  ('EG', 'shein', 'SHEIN', 'https://www.shein.com/', 'fashion_home', 'shein', 3),
  ('EG', 'carrefour', 'Carrefour', 'https://www.carrefouregypt.com/', 'grocery', null, 4),
  ('EG', 'talabat', 'Talabat', 'https://www.talabat.com/egypt', 'food', null, 5),
  ('SA', 'amazon', 'Amazon', 'https://www.amazon.sa/', 'general', null, 1),
  ('SA', 'noon', 'Noon', 'https://www.noon.com/saudi-en/', 'general', null, 2),
  ('SA', 'shein', 'SHEIN', 'https://www.shein.com/', 'fashion_home', 'shein', 3),
  ('SA', 'carrefour', 'Carrefour', 'https://www.carrefourksa.com/', 'grocery', null, 4)
on conflict (country, store_key) do nothing;

-- كرون أسبوعي (الاثنين ٠٥:٤٠ UTC). نفس سر zad-trend-surge (ZAD_TREND_CRON_SECRET / vault zad_trend_cron_secret): مفيش سر جديد.
-- مارنّش لو pg_cron أو zad_cron_secret مش موجودين (سكراتش الاختبار).
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') and to_regproc('public.zad_cron_secret(text)') is not null then
    -- dynamic: cron.* is never parsed when pg_cron is absent (scratch databases)
    execute $job$
      select cron.schedule(
        'zad-trending-pages-weekly',
        '40 5 * * 1',
        $cron$
        select net.http_post(
          url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-trending-pages',
          headers := jsonb_build_object(
            'X-Trend-Cron-Secret', public.zad_cron_secret('zad_trend_cron_secret'),
            'Content-Type', 'application/json'
          ),
          body := '{}'::jsonb,
          timeout_milliseconds := 55000
        );
        $cron$
      )
      where not exists (select 1 from cron.job where jobname = 'zad-trending-pages-weekly')
    $job$;
  end if;
end $$;
