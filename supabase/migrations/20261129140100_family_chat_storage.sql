-- مرفقات شات العيلة (U3): دلو خاص `family-chat`، المسار <family_id>/<user_id>/<ملف>.
-- القراية لأي فرد في العيلة (get_my_family_ids)، والرفع لصاحب المسار في عيلته بس، والمسح لصاحبه. ١٠ ميجا، صور ومستندات بس.
-- (مفيش تست SQL محلي: سكيما storage مش في الحاوية المؤقتة. قفل المسار نفسه متختبر في تريجر الرسالة.)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('family-chat', 'family-chat', false, 10485760, array[
  'image/jpeg','image/png','image/webp','application/pdf','text/plain',
  'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'])
on conflict (id) do nothing;

drop policy if exists family_chat_read on storage.objects;
create policy family_chat_read on storage.objects for select to authenticated
using (bucket_id = 'family-chat' and (storage.foldername(name))[1] in (select public.get_my_family_ids()::text));
drop policy if exists family_chat_insert on storage.objects;
create policy family_chat_insert on storage.objects for insert to authenticated
with check (bucket_id = 'family-chat'
  and (storage.foldername(name))[1] in (select public.get_my_family_ids()::text)
  and (storage.foldername(name))[2] = auth.uid()::text);
drop policy if exists family_chat_delete on storage.objects;
create policy family_chat_delete on storage.objects for delete to authenticated
using (bucket_id = 'family-chat' and (storage.foldername(name))[2] = auth.uid()::text);
