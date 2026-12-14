-- 3.4: «مش صح»: memory.fact_disputed من الباب (سحب/تصحيح + شاهد قبر)، upsert مايرجّعش الغلط، والمجمّدة محمية من resolve_conflict وreplace_single.
-- بعد سلسلة memory_fact_door + memory_dispute_scaffold + 20261232170000. Scratch بس.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;

insert into public.zad_memory (id, user_id, scope, note) values
  ('b1000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'diet', 'مابياكلش سمك'),
  ('b1000000-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'work', 'بيشتغل في بنك'),
  ('b1000000-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'pet', 'عنده قطة');

-- سحب: الصف يتشال، والنص القديم يتسجّل، وupsert بنفس النص مايرجّعوش ('retired') وملوش صف.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_disputed","client_event_id":"x1","payload":{"id":"b1000000-0000-0000-0000-000000000001"}}') ->> 'ok')::boolean, 'dispute retires');
select pg_temp.check((select count(*) = 0 from zad_memory where id = 'b1000000-0000-0000-0000-000000000001'), 'retired fact is gone');
select pg_temp.check((select count(*) = 1 from zad_memory_tombstone where note_key = 'مابياكلش سمك'), 'tombstone written');
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'diet', 'مابياكلش سمك') = 'retired', 'upsert refuses the retired fact');
select pg_temp.check((select count(*) = 0 from zad_memory where scope = 'diet'), 'and writes nothing');
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'diet', 'بياكل سمك') = 'inserted', 'a different fact still goes in');
-- التوم ستون للعميل نفسه بس.
select pg_temp.check(zad_memory_upsert('22222222-2222-2222-2222-222222222222', 'diet', 'مابياكلش سمك') = 'inserted', 'neighbour is not affected');

-- تصحيح: نفس الصف بالنص الجديد، والقديم متسجّل.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_disputed","client_event_id":"x2","payload":{"id":"b1000000-0000-0000-0000-000000000002","note":"بيشتغل في شركة"}}') ->> 'ok')::boolean, 'dispute corrects');
select pg_temp.check((select note = 'بيشتغل في شركة' and changed_at is not null from zad_memory where id = 'b1000000-0000-0000-0000-000000000002'), 'corrected in place');
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'work', 'بيشتغل في بنك') = 'retired', 'the old wording is refused');

-- الجار والـid الغلط.
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"memory.fact_disputed","client_event_id":"x3","payload":{"id":"b1000000-0000-0000-0000-000000000003"}}') ->> 'reason') = 'fact_not_found', 'neighbour cannot dispute');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_disputed","client_event_id":"x4","payload":{"id":"zzz"}}') ->> 'reason') = 'fact_id_invalid', 'id must be uuid');
select pg_temp.check((select count(*) = 1 from zad_memory where id = 'b1000000-0000-0000-0000-000000000003'), 'neighbour left it alone');
-- العميل قالها بنفسه: clear بيشيل الشاهد وupsert بيحفظ؛ ومرة تانية من غير clear (استخلاص زاد) ما يتحفظش.
select pg_temp.check(zad_memory_tombstone_clear('11111111-1111-1111-1111-111111111111', 'مابياكلش سمك'), 'user restating clears the tombstone');
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'diet2', 'مابياكلش سمك') = 'inserted', 'saved after the clear');
select pg_temp.check(not zad_memory_tombstone_clear('11111111-1111-1111-1111-111111111111', 'مابياكلش سمك'), 'nothing left to clear');
-- انتهت الصلاحية: بيرجع يتحفظ.
update zad_memory_tombstone set expires_at = now() - interval '1 day' where note_key = 'بيشتغل في بنك';
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'work2', 'بيشتغل في بنك') = 'inserted', 'an expired tombstone lets it back');

-- المجمّدة: resolve_conflict بيرفض وreplace_single بيسيبها.
select pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_frozen","client_event_id":"f1","payload":{"id":"b1000000-0000-0000-0000-000000000003","frozen":true}}');
select pg_temp.check((zad_memory_resolve_conflict('11111111-1111-1111-1111-111111111111', 'b1000000-0000-0000-0000-000000000003', 'pet', 'عنده كلب') ->> 'reason') = 'frozen', 'resolve_conflict honours frozen');
select pg_temp.check((select superseded_by is null and note = 'عنده قطة' from zad_memory where id = 'b1000000-0000-0000-0000-000000000003'), 'frozen fact unchanged by resolve_conflict');
select pg_temp.check(zad_memory_replace_single('11111111-1111-1111-1111-111111111111', 'pet', 'عنده كلب', 0.9) = 'b1000000-0000-0000-0000-000000000003', 'replace_single returns the frozen row');
select pg_temp.check((select note = 'عنده قطة' from zad_memory where id = 'b1000000-0000-0000-0000-000000000003'), 'frozen fact unchanged by replace_single');
select pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_frozen","client_event_id":"f2","payload":{"id":"b1000000-0000-0000-0000-000000000003","frozen":false}}');
select pg_temp.check((zad_memory_resolve_conflict('11111111-1111-1111-1111-111111111111', 'b1000000-0000-0000-0000-000000000003', 'pet', 'عنده كلب') ->> 'ok')::boolean, 'resolve_conflict works once unfrozen');

-- الجدول: RLS للمالك قراية بس، ومفيش كتابة من العميل.
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', '22222222-2222-2222-2222-222222222222', 'role', 'authenticated')::text, false);
select pg_temp.check((select count(*) = 0 from public.zad_memory_tombstone where note_key = 'مابياكلش سمك' and user_id = '11111111-1111-1111-1111-111111111111'), 'neighbour reads no tombstone');
do $$ begin
  insert into public.zad_memory_tombstone (user_id, note_key) values ('22222222-2222-2222-2222-222222222222', 'x');
  raise exception 'FAILED: client wrote a tombstone';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'memory_dispute: all checks passed';
