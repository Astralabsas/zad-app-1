-- E28-7: كاش «تجاهل المرسل» بيعيش بعد الـcold start. بعد ٣ تصنيفات تجاهل نظيفة ورا بعض لنفس المرسل بنتخطى الموديل ٧ أيام.
-- ملحوظة الباب: قاعدة «كل كتابة لبيانات المستخدم عن طريق zad_commit_intent» ماتنطبقش هنا. ده كاش مشتق (بيتبني من قرارات
-- البوابة وممكن يتمسح من غير ما يضيع أي حاجة للمستخدم)، مش بيانات مستخدم. بيتكتب من السيرفر بس (service role)، والعميل
-- مالوش أي كتابة. الـRLS: المالك يقرا صفه بس.
-- shared_text مرسل واحد لكل الناس: السيرفر مابيكتبهوش أبداً (commit 5451044d)، والجدول بيرفضه كمان كقيد.
create table if not exists public.zad_sender_ignore_cache (
  user_id uuid not null references auth.users(id) on delete cascade,
  sender_key text not null check (sender_key <> '' and sender_key <> 'zad.shared_text' and length(sender_key) <= 100),
  ignored_count integer not null default 0 check (ignored_count >= 0),
  other_count integer not null default 0 check (other_count >= 0),
  last_clean_at timestamptz not null default now(),
  ignore_until timestamptz,
  primary key (user_id, sender_key)
);
alter table public.zad_sender_ignore_cache enable row level security;
drop policy if exists zad_sender_ignore_cache_owner_read on public.zad_sender_ignore_cache;
create policy zad_sender_ignore_cache_owner_read on public.zad_sender_ignore_cache for select using ((select auth.uid()) = user_id);
revoke all on public.zad_sender_ignore_cache from public, anon, authenticated;
grant select on public.zad_sender_ignore_cache to authenticated;
grant all on public.zad_sender_ignore_cache to service_role;
