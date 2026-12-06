-- بند ٥٦ (المالك ٢٠٢٦-١٢-٠٦): صورة الأكلة من Pexels، والكاش في داتابيز زاد عشان الكوتة ماتتحرقش.
--
-- عالمي: صف واحد لكل اسم أكلة مطبّع (حروف صغيرة ومسافات مقصوصة)، من غير user_id ومن غير أي حاجة تخص عميل.
-- فمفيش حاجة تتصدّر أو تتمسح مع الحساب. الكتابة والقراية من service_role بس (الأكشن dish_image في zad-core-intelligence)؛
-- RLS شغّال من غير سياسات، والعميل مابيقراش الجدول مباشرة ولا بيبعت أي id.
-- المصدر مذكور: اسم المصوّر ولينكه ولينك الصورة (شرط Pexels). found=false تخزين لـ«مفيش نتيجة» بمدة أقصر (التنظيف في الكود).

create table if not exists public.zad_dish_images (
  name_key text primary key check (name_key = btrim(name_key) and char_length(name_key) between 1 and 120),
  found boolean not null,
  image_url text check (image_url is null or (image_url ~ '^https://' and char_length(image_url) <= 600)),
  thumb_url text check (thumb_url is null or (thumb_url ~ '^https://' and char_length(thumb_url) <= 600)),
  photographer text check (photographer is null or char_length(photographer) <= 120),
  photographer_url text check (photographer_url is null or (photographer_url ~ '^https://' and char_length(photographer_url) <= 600)),
  photo_url text check (photo_url is null or (photo_url ~ '^https://' and char_length(photo_url) <= 600)),
  fetched_at timestamptz not null default now(),
  -- الصورة الموجودة لازم يكون معاها رابطها ومصدرها
  check (not found or (image_url is not null and photographer is not null and photo_url is not null))
);

alter table public.zad_dish_images enable row level security;
revoke all on table public.zad_dish_images from public, anon, authenticated;
grant select, insert, update on table public.zad_dish_images to service_role;
