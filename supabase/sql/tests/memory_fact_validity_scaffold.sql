-- قبل 20261231880000: scratch_scaffold ثم memory_scaffold ثم 20261003100000 و20261006000000 ثم ده.
-- صفين قديمين (واحد منهم مؤقت) عشان الميجريشن ماتخترعش ليهم مصدر وماتلمسش صلاحيتهم.
\set ON_ERROR_STOP on
insert into auth.users values ('00000000-0000-0000-0000-0000000000f1') on conflict do nothing;
insert into public.zad_memory (id, user_id, scope, note, confidence, valid_from, valid_until, created_at) values
  ('f1000000-0000-4000-8000-000000000001', '00000000-0000-0000-0000-0000000000f1', 'general', 'بيحب الشاي بالنعناع', 0.8,
   now() - interval '10 days', null, now() - interval '10 days'),
  ('f1000000-0000-4000-8000-000000000002', '00000000-0000-0000-0000-0000000000f1', 'general', 'عندهم ضيوف من اسكندرية', 0.6,
   now() - interval '1 day', now() + interval '5 days', now() - interval '1 day');
