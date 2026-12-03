-- «مش قادر أحط صورة» (٢٠٢٦-١٢-٠٣): رفع الصورة بـupsert بيقرا الصف قبل ما يكتبه، فمحتاج سياسة SELECT على storage.objects.
-- على الحي `avatars_public_read` (من 20260724040000) مش موجودة، فكل رفع بيرجع 42501 (UpsertObjectProbe) والدلو فاضي.
-- القراية لصاحب الملف بس: الصور بتتعرض من رابط الدلو العام اللي مابيحتاجش سياسة، فمفيش داعي لقايمة عامة بكل الملفات.
drop policy if exists "avatars_owner_read" on storage.objects;
create policy "avatars_owner_read"
on storage.objects for select
to authenticated
using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
