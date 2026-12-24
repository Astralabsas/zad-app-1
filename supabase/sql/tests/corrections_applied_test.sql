-- تصحيح العميل بيتطبّق المرة الجاية (migration 20261233920000), on a scratch database:
--
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/corrections_lessons_scaffold.sql
--   psql < supabase/sql/tests/corrections_applied_scaffold.sql
--   psql < supabase/migrations/20261019210000_eval_results.sql
--   psql < supabase/migrations/20261025021500_eval_nightly.sql
--   psql < supabase/migrations/20261025061500_corrections_lessons.sql
--   psql < supabase/migrations/20261233920000_corrections_are_applied.sql
--   psql < supabase/sql/tests/corrections_applied_test.sql

\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
create or replace function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
-- One new row, as a channel writes it; answers the category that was kept.
create or replace function pg_temp.logged(p_user uuid, p_title text, p_merchant text, p_category text, p_source text)
returns text language sql as $$
  insert into public.zad_transactions (user_id, title, merchant_name, category, source_type)
  values (p_user, p_title, p_merchant, p_category, p_source) returning category
$$;
grant execute on function pg_temp.logged(uuid, text, text, text, text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set server 'select set_config(''request.jwt.claims'', ''{"role":"service_role"}'', false);'
\set QUIET 0

-- A bank message lands without a category, and the customer puts it right in the app.
:server
select pg_temp.check(pg_temp.logged(:a, 'دفع بطاقة', 'كارفور المعادي', 'أخرى', 'notification_listener') = 'أخرى', 'nothing learned yet: the row keeps what came');
set role authenticated;
select pg_temp.who(:a);
update public.zad_transactions set category = 'بقالة' where user_id = :a and merchant_name = 'كارفور المعادي';
reset role;

-- The next one from the same shop takes the customer's answer, whatever channel wrote it.
:server
select pg_temp.check(pg_temp.logged(:a, 'دفع بطاقة', 'كارفور المعادى', 'أخرى', 'notification_listener') = 'البقالة', 'the next bank message is filed the way the customer said');
select pg_temp.check(pg_temp.logged(:a, 'كارفور المعادي', null, null, 'telegram') = 'البقالة', 'a Telegram row named after the shop too');
select pg_temp.check(pg_temp.logged(:a, 'شراء', 'كارفور المعادي', 'الملابس', 'chat') = 'الملابس', 'another category said in the message stays');
select pg_temp.check(pg_temp.logged(:a, 'شراء', 'سيركل كي', 'أخرى', 'notification_listener') = 'أخرى', 'another shop is not touched');
select pg_temp.check(pg_temp.logged(:b, 'دفع بطاقة', 'كارفور المعادي', 'أخرى', 'notification_listener') = 'أخرى', 'another customer is not touched');

-- The same wrong guess again, and a change of mind: the newest answer wins.
select pg_temp.check(public.zad_record_correction(:a, 'category', 'قهوة', 'المطاعم', 'الترفيه', 'chat'), 'a correction from the chat');
select pg_temp.check(pg_temp.logged(:a, 'قهوه', null, 'مطاعم', 'chat') = 'الترفيه', 'the same mistake is not made twice');
select pg_sleep(0.01);
select pg_temp.check(public.zad_record_correction(:a, 'category', 'قهوة', 'الترفيه', 'المطاعم', 'chat'), 'the customer changes their mind');
select pg_temp.check(pg_temp.logged(:a, 'قهوة', null, 'الترفيه', 'chat') = 'المطاعم', 'the newest answer wins');

-- What the customer types by hand in the app is theirs.
set role authenticated;
select pg_temp.who(:a);
select pg_temp.check(pg_temp.logged(:a, 'كارفور المعادي', null, 'أخرى', null) = 'أخرى', 'a row typed by hand keeps the category chosen');
select pg_temp.check(pg_temp.logged(:a, 'دفع بطاقة', 'كارفور المعادي', 'أخرى', 'notification_listener') = 'البقالة', 'a bank message confirmed in the app is filed the way the customer said');
reset role;

-- A lesson that cannot be read never stops money from being recorded.
create or replace function public.zad_redact_lesson(p text) returns text language plpgsql as $$ begin raise exception 'broken lesson'; end $$;
:server
select pg_temp.check(pg_temp.logged(:a, 'دفع بطاقة', 'كارفور المعادي', 'أخرى', 'notification_listener') = 'أخرى', 'a broken lesson: the money is still recorded');
