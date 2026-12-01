-- E8.2: نص موجز الصبح بيتخزن عشان يتعرض جوه التطبيق. كل فرد يقرا صفوفه بس (نص كل فرد متفلتر له أصلاً بمصفوفة
-- الرؤية)، وأعمدة العرض بس: item_ids وstatus فاضلين لمفتاح الخدمة. مفيش كتابة من العميل، وanon مقفول.

alter table public.zad_family_digest_log add column if not exists title text;
alter table public.zad_family_digest_log add column if not exists body text;

revoke all on public.zad_family_digest_log from public, anon, authenticated;
grant select (user_id, digest_date, title, body, created_at) on public.zad_family_digest_log to authenticated;

drop policy if exists user_reads_own_family_digest on public.zad_family_digest_log;
create policy user_reads_own_family_digest on public.zad_family_digest_log
  for select to authenticated using (user_id = (select auth.uid()));
