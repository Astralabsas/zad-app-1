-- 20261233100000: moving up to a paid plan says what it includes, once; renewals and downgrades say nothing.
\set ON_ERROR_STOP on
create or replace function pg_temp.ok(p boolean, m text) returns void language plpgsql as $$
begin if p is not true then raise exception 'FAILED: %', m; end if; end $$;
insert into public.zad_users (id, ui_language) values ('00000000-0000-0000-0000-0000000000f1', null), ('00000000-0000-0000-0000-0000000000f2', 'tr');
insert into public.zad_entitlements (user_id) select id from public.zad_users where id::text like '%f_';
delete from public.app_notifications;

update public.zad_entitlements set tier = 'starter' where user_id = '00000000-0000-0000-0000-0000000000f1';
select pg_temp.ok((select count(*) = 1 and bool_and(bot_push) and bool_and(title = 'أهلاً بيك في الباقة الأساسية') and bool_and(message like '%300 محاولة%')
  from public.app_notifications), 'one welcome, with the plan''s own number, for the bot too');
update public.zad_entitlements set tier = 'starter', tier_expires_at = now() where user_id = '00000000-0000-0000-0000-0000000000f1';
select pg_temp.ok((select count(*) from public.app_notifications) = 1, 'a renewal says nothing');
update public.zad_entitlements set tier = 'free' where user_id = '00000000-0000-0000-0000-0000000000f1';
update public.zad_entitlements set tier = 'starter' where user_id = '00000000-0000-0000-0000-0000000000f1';
select pg_temp.ok((select count(*) from public.app_notifications) = 1, 'a downgrade says nothing, and the same day is not repeated');
update public.zad_entitlements set tier = 'plus' where user_id = '00000000-0000-0000-0000-0000000000f2';
select pg_temp.ok((select title || message from public.app_notifications where user_id = '00000000-0000-0000-0000-0000000000f2') like 'Zad Plus paketine hoş geldin%1000%', 'in the customer''s language');
select pg_temp.ok(public.zad_plan_welcome_text('free') is null, 'no text for the free plan');
\echo plan_welcome: all checks passed
