-- P3.2 hybrid memory search (migration 20261129100000): zad_arabic_norm + zad_memory_hybrid_search on a scratch
-- database. Needs pgvector (pgvector/pgvector:pg17, what CI runs). Chain, each file on the same fresh database:
--   scratch_scaffold.sql, memory_scaffold.sql, memory_hybrid_search_scaffold.sql,
--   20260824171000_fix_stale_memory_embeddings.sql, 20261003100000_memory_entities_and_time.sql,
--   20261113050000_memory_heals.sql, 20261113150000_vector_to_extensions.sql,
--   20261122150000_memory_member_and_pause.sql, 20261129100000_memory_hybrid_search.sql, this file.
-- U (a1) owns the notes, O (f1) is another account. Raises on the first failed check.

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

insert into auth.users values ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000f1')
  on conflict do nothing;
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
-- Unit vector on axis k, or the sum of axes k and k2 (cosine to axis k = 0.707, to axis k2 = 0.707).
create or replace function pg_temp.vec(k int, k2 int default null) returns extensions.vector language sql as $$
  select (select array_agg((case when i = k or i = k2 then 1 else 0 end)::real order by i)
            from generate_series(1, 768) i)::extensions.vector(768) $$;

do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000a1';
  o uuid := '00000000-0000-0000-0000-0000000000f1';
  m1 uuid; m2 uuid; nid uuid; r record; n int;
begin
  -- zad_arabic_norm
  perform pg_temp.check(public.zad_arabic_norm('  لَبَنٌ  أطفالـ ') = 'لبن اطفال', 'norm: tashkeel, tatweel, whitespace');
  perform pg_temp.check(public.zad_arabic_norm('أإآٱ') = 'اااا', 'norm: alef variants fold to alef');
  perform pg_temp.check(public.zad_arabic_norm('مستشفى مدرسة') = 'مستشفي مدرسه', 'norm: ى to ي, ة to ه');
  perform pg_temp.check(public.zad_arabic_norm('٠١٢٣٤٥٦٧٨٩ ۰۱۲۳۴۵۶۷۸۹ ABC') = '0123456789 0123456789 abc', 'norm: digits and lowercase');
  perform pg_temp.check((select provolatile = 'i' and proparallel = 's' from pg_proc where proname = 'zad_arabic_norm'), 'norm: immutable + parallel safe');

  -- text-only hit despite tashkeel / hamza / ة differences
  insert into public.zad_memory (user_id, scope, note) values (u, 'general', 'شريت لبن أطفال');
  insert into public.zad_memory (user_id, scope, note) values (u, 'general', 'عندي سيارة قديمة');
  insert into public.zad_memory (user_id, scope, note) values (u, 'general', 'حاجة مالهاش دعوة');
  select * into r from public.zad_memory_hybrid_search(u, 'لَبَن اطفال');
  perform pg_temp.check(r.note = 'شريت لبن أطفال' and r.txt_rank = 1 and r.vec_rank is null, 'text leg: tashkeel + hamza variations match');
  select count(*) into n from public.zad_memory_hybrid_search(u, 'لَبَن اطفال');
  perform pg_temp.check(n = 1, 'text leg: unrelated notes are not returned');
  select * into r from public.zad_memory_hybrid_search(u, 'سياره');
  perform pg_temp.check(r.note = 'عندي سيارة قديمة', 'text leg: ة vs ه');
  perform pg_temp.check(abs(r.score - 1.0 / 61) < 1e-6, 'score of a single-leg rank-1 hit is 1/61');
  delete from public.zad_memory where user_id = u;

  -- vector-only hit
  insert into public.zad_memory (user_id, scope, note, embedding) values (u, 'general', 'xxx yyy', pg_temp.vec(1));
  insert into public.zad_memory (user_id, scope, note, embedding) values (u, 'general', 'ppp qqq', pg_temp.vec(2));
  select * into r from public.zad_memory_hybrid_search(u, 'قطه', pg_temp.vec(1));
  perform pg_temp.check(r.note = 'xxx yyy' and r.vec_rank = 1 and r.txt_rank is null, 'vector leg: closest note first, no text rank');
  select count(*) into n from public.zad_memory_hybrid_search(u, 'قطه', pg_temp.vec(1));
  perform pg_temp.check(n = 2, 'vector leg: orthogonal note still ranked (same as semantic_search)');
  select count(*) into n from public.zad_memory_hybrid_search(u, '', pg_temp.vec(1));
  perform pg_temp.check(n = 2, 'empty text + embedding = vector leg only');
  delete from public.zad_memory where user_id = u;

  -- a row in both legs outranks rows in one leg
  insert into public.zad_memory (user_id, scope, note, embedding) values (u, 'general', 'قهوة تركي', pg_temp.vec(1, 2));
  insert into public.zad_memory (user_id, scope, note, embedding) values (u, 'general', 'حاجة تانية', pg_temp.vec(1));
  insert into public.zad_memory (user_id, scope, note) values (u, 'general', 'قهوه بس');
  select * into r from public.zad_memory_hybrid_search(u, 'قهوة', pg_temp.vec(1));
  perform pg_temp.check(r.note = 'قهوة تركي' and r.vec_rank = 2 and r.txt_rank is not null, 'RRF: row in both legs ranks first');
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(u, 'قهوة', pg_temp.vec(1))) = 3, 'RRF: all three rows returned');
  perform pg_temp.check((select score from public.zad_memory_hybrid_search(u, 'قهوة', pg_temp.vec(1)) where note = 'قهوة تركي')
                      > (select max(score) from public.zad_memory_hybrid_search(u, 'قهوة', pg_temp.vec(1)) where note <> 'قهوة تركي'), 'RRF: both-legs score is higher');
  -- null embedding: text leg only
  select count(*) into n from public.zad_memory_hybrid_search(u, 'قهوة', null);
  perform pg_temp.check(n = 2, 'null embedding: text leg only');
  -- empty query + no embedding
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(u, '', null)) = 0, 'empty query, null embedding = 0 rows');
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(u, null, null)) = 0, 'null query, null embedding = 0 rows');
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(u, '  ؟ ', null)) = 0, 'punctuation-only query = 0 rows');
  delete from public.zad_memory where user_id = u;

  -- excluded rows
  insert into public.zad_memory (user_id, scope, note, embedding) values (u, 'general', 'شاي حي', pg_temp.vec(1)) returning id into nid;
  insert into public.zad_memory (user_id, scope, note, embedding) values (u, 'general', 'شاي قديم', pg_temp.vec(1));
  update public.zad_memory set superseded_by = nid where note = 'شاي قديم';
  insert into public.zad_memory (user_id, scope, note, embedding, valid_from, valid_until) values (u, 'general', 'شاي منتهي', pg_temp.vec(1), now() - interval '5 days', now() - interval '1 day');
  insert into public.zad_memory (user_id, scope, note, embedding, paused_until) values (u, 'general', 'شاي متوقف', pg_temp.vec(1), now() + interval '3 days');
  insert into public.zad_memory (user_id, scope, note, embedding, paused_until) values (u, 'general', 'شاي رجع', pg_temp.vec(1), now() - interval '3 days');
  insert into public.zad_memory (user_id, scope, note, embedding) values (o, 'general', 'شاي بتاع حد تاني', pg_temp.vec(1));
  select count(*) into n from public.zad_memory_hybrid_search(u, 'شاي', pg_temp.vec(1));
  perform pg_temp.check(n = 2, 'superseded / expired / paused / other-user rows are excluded');
  perform pg_temp.check(not exists (select 1 from public.zad_memory_hybrid_search(u, 'شاي', pg_temp.vec(1)) where note in ('شاي قديم', 'شاي منتهي', 'شاي متوقف', 'شاي بتاع حد تاني')), 'excluded notes are not in the result');
  perform pg_temp.check(exists (select 1 from public.zad_memory_hybrid_search(u, 'شاي', pg_temp.vec(1)) where note = 'شاي رجع'), 'a pause that ended is visible again');
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(o, 'شاي', pg_temp.vec(1))) = 1, 'the other account sees only its own note');
  delete from public.zad_memory where user_id in (u, o);

  -- limit
  insert into public.zad_memory (user_id, scope, note) select u, 'general', 'جبنة رقم ' || i from generate_series(1, 6) i;
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(u, 'جبنه', null, 3)) = 3, 'limit is respected');
  delete from public.zad_memory where user_id = u;

  -- Arabic-Indic digits in the query match ASCII digits in the note
  insert into public.zad_memory (user_id, scope, note) values (u, 'general', 'الايجار 4500 جنيه');
  select * into r from public.zad_memory_hybrid_search(u, '٤٥٠٠');
  perform pg_temp.check(r.note = 'الايجار 4500 جنيه', 'Arabic-Indic digits match ASCII digits');
  delete from public.zad_memory where user_id = u;

  -- member handling: p_member null = whole home; else that member + household-wide notes
  insert into public.zad_household_members (user_id, display_name, kind) values (u, 'سارة', 'adult') returning id into m1;
  insert into public.zad_household_members (user_id, display_name, kind) values (u, 'علي', 'child') returning id into m2;
  insert into public.zad_memory (user_id, scope, note, member_id) values (u, 'general', 'بيحب الجيم سارة', m1);
  insert into public.zad_memory (user_id, scope, note, member_id) values (u, 'general', 'بيحب الجيم علي', m2);
  insert into public.zad_memory (user_id, scope, note) values (u, 'general', 'البيت بيحب الجيم');
  perform pg_temp.check((select count(*) from public.zad_memory_hybrid_search(u, 'الجيم')) = 3, 'member null: whole home');
  perform pg_temp.check((select array_agg(note order by note) from public.zad_memory_hybrid_search(u, 'الجيم', null, 12, m1))
                      = array['البيت بيحب الجيم', 'بيحب الجيم سارة'], 'member set: that member + household-wide');
  delete from public.zad_memory where user_id = u;

  -- grants: service_role only
  perform pg_temp.check(not has_function_privilege('authenticated', 'public.zad_memory_hybrid_search(uuid, text, extensions.vector, integer, uuid)', 'execute'), 'authenticated cannot execute');
  perform pg_temp.check(not has_function_privilege('anon', 'public.zad_memory_hybrid_search(uuid, text, extensions.vector, integer, uuid)', 'execute'), 'anon cannot execute');
  perform pg_temp.check(has_function_privilege('service_role', 'public.zad_memory_hybrid_search(uuid, text, extensions.vector, integer, uuid)', 'execute'), 'service_role can execute');
end $$;
