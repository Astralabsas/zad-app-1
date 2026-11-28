-- P2.8: سجل موجز الصبح لكل فرد (مرة في اليوم). الموجز نفسه خلف ZAD_FAMILY_DIGEST (مقفول افتراضياً)،
-- فالكرون بيصحّى الفانكشن وهي بترد skipped من غير ما تقرا حاجة لحد ما المالك يفتح الفلاج.
-- الجدول لمفتاح الخدمة بس (RLS مفعّلة من غير سياسات، وصلاحيات العميل مسحوبة): السجل فيه معرّفات بنود أفراد تانيين.

create table if not exists public.zad_family_digest_log (
  user_id uuid not null references auth.users(id) on delete cascade,
  digest_date date not null,
  item_ids text[] not null default '{}',
  status text,
  created_at timestamptz not null default now(),
  primary key (user_id, digest_date)
);
alter table public.zad_family_digest_log enable row level security;
revoke all on public.zad_family_digest_log from public, anon, authenticated;
