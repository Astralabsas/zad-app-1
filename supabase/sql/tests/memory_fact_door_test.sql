-- 3.4/3.7: memory.fact_corrected / fact_frozen / fact_deleted من الباب + RLS الجار + حارس 'frozen'. بعد سلسلة modes_door + memory_fact_door_scaffold + 20261232130000. Scratch بس.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;
create function pg_temp.as_user(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false) $$;

insert into public.zad_memory (id, user_id, scope, note, confidence, embedding) values
  ('a1000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'general', 'بيحب الجبنة', 0.5, 'old'),
  ('a1000000-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'diet', 'مابياكلش سمك', 0.6, null),
  ('a1000000-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'work', 'بيشتغل ليلاً', 0.6, null);

-- تصحيح: نفس الصف، النص الجديد، changed_at، والـembedding اتمسح، والثقة طلعت. valid_from ثابتة (من إمتى).
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_corrected","client_event_id":"f1","payload":{"id":"a1000000-0000-0000-0000-000000000001","note":"بقى مابيحبش الجبنة"}}') ->> 'ok')::boolean, 'correct');
select pg_temp.check((select note = 'بقى مابيحبش الجبنة' and changed_at is not null and embedding is null and confidence >= 0.949  -- real: 0.95 is stored as 0.9499999
  and valid_from <= created_at + interval '1 second' from zad_memory where id = 'a1000000-0000-0000-0000-000000000001'), 'corrected in place');
select pg_temp.check((select count(*) = 0 from zad_memory where note = 'بيحب الجبنة'), 'the old wording is gone');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_corrected","client_event_id":"f2","payload":{"id":"a1000000-0000-0000-0000-000000000001","note":"x"}}') ->> 'reason') = 'note_invalid', 'note too short');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_corrected","client_event_id":"f3","payload":{"id":"nope","note":"ماشي"}}') ->> 'reason') = 'fact_id_invalid', 'id must be uuid');

-- الجار: مايصحّحش ولا يجمّد ولا يمسح حقيقة غيره (الباب)، والصف زي ما هو.
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"memory.fact_corrected","client_event_id":"n1","payload":{"id":"a1000000-0000-0000-0000-000000000002","note":"اتغيّرت"}}') ->> 'reason') = 'fact_not_found', 'neighbour correct');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"memory.fact_frozen","client_event_id":"n2","payload":{"id":"a1000000-0000-0000-0000-000000000002","frozen":true}}') ->> 'reason') = 'fact_not_found', 'neighbour freeze');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"memory.fact_deleted","client_event_id":"n3","payload":{"id":"a1000000-0000-0000-0000-000000000002"}}') ->> 'reason') = 'fact_not_found', 'neighbour delete');
select pg_temp.check((select note = 'مابياكلش سمك' and not frozen and changed_at is null from zad_memory where id = 'a1000000-0000-0000-0000-000000000002'), 'untouched');

-- RLS المباشر (أي عميل بالـJWT بتاعه): الجار مايشوفش ولا يعدّل ولا يمسح، والمالك يشوف.
set role authenticated;
select pg_temp.as_user('22222222-2222-2222-2222-222222222222');
select pg_temp.check((select count(*) = 0 from public.zad_memory), 'neighbour reads nothing');
do $$ declare n int; begin
  update public.zad_memory set note = 'اتحرّفت', frozen = false where id = 'a1000000-0000-0000-0000-000000000002';
  get diagnostics n = row_count; if n <> 0 then raise exception 'FAILED: neighbour updated a fact'; end if;
  delete from public.zad_memory where id = 'a1000000-0000-0000-0000-000000000002';
  get diagnostics n = row_count; if n <> 0 then raise exception 'FAILED: neighbour deleted a fact'; end if;
end $$;
select pg_temp.as_user('11111111-1111-1111-1111-111111111111');
select pg_temp.check((select count(*) = 3 from public.zad_memory), 'owner reads own');
reset role;
select set_config('request.jwt.claims', '{}', false);
select pg_temp.check((select note = 'مابياكلش سمك' from zad_memory where id = 'a1000000-0000-0000-0000-000000000002'), 'still untouched after the neighbour tried');

-- تجميد: بيتقري عادي، والكتابة التلقائية (upsert) بتقف بـ'frozen' ومابتقوّيش ولا بتغيّر؛ وفك التجميد بيرجّعها.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_frozen","client_event_id":"z1","payload":{"id":"a1000000-0000-0000-0000-000000000002","frozen":true}}') ->> 'ok')::boolean, 'freeze');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_frozen","client_event_id":"z2","payload":{"id":"a1000000-0000-0000-0000-000000000002","frozen":"yes"}}') ->> 'reason') = 'frozen_invalid', 'frozen must be boolean');
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'diet', 'مابياكلش سمك') = 'frozen', 'upsert stops on a frozen fact');
select pg_temp.check((select evidence_count = 1 and count(*) over () = 1 from zad_memory where scope = 'diet'), 'frozen one not strengthened, no duplicate');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_frozen","client_event_id":"z3","payload":{"id":"a1000000-0000-0000-0000-000000000002","frozen":false}}') ->> 'ok')::boolean, 'unfreeze');
select pg_temp.check(zad_memory_upsert('11111111-1111-1111-1111-111111111111', 'diet', 'مابياكلش سمك') = 'strengthened', 'upsert works again');
-- العميل لسه يصحّح المجمّدة بإيده.
select pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_frozen","client_event_id":"z4","payload":{"id":"a1000000-0000-0000-0000-000000000002","frozen":true}}');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_corrected","client_event_id":"z5","payload":{"id":"a1000000-0000-0000-0000-000000000002","note":"بياكل سمك"}}') ->> 'ok')::boolean, 'owner corrects a frozen fact');
select pg_temp.check((select frozen and note = 'بياكل سمك' from zad_memory where id = 'a1000000-0000-0000-0000-000000000002'), 'still frozen with the new value');

-- مسح: الصف يتشال، ومرة تانية fact_not_found.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_deleted","client_event_id":"d1","payload":{"id":"a1000000-0000-0000-0000-000000000003"}}') ->> 'ok')::boolean, 'delete');
select pg_temp.check((select count(*) = 0 from zad_memory where id = 'a1000000-0000-0000-0000-000000000003'), 'deleted row is gone');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"memory.fact_deleted","client_event_id":"d2","payload":{"id":"a1000000-0000-0000-0000-000000000003"}}') ->> 'reason') = 'fact_not_found', 'delete twice');

-- دالة المجال مقفولة على السيرفر نفسه.
set role service_role;
do $$ begin
  perform zad_intent_memory('11111111-1111-1111-1111-111111111111', 'memory.fact_deleted', '{}'::jsonb, now());
  raise exception 'FAILED: service_role can call zad_intent_memory';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'memory_fact_door: all checks passed';
