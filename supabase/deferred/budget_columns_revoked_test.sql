-- P2.5b م٢ (ج): بعد supabase/deferred/20261129080000_revoke_budget_columns_select.sql. محلياً بس (مش في قايمة الـCI).
-- Chain: نفس سلسلة supabase/sql/tests/budget_reads_test.sql (لحد 20261129070000)، وبعدها الـdeferred revoke، وبعدها الملف ده.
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
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
grant execute on function pg_temp.who(uuid) to authenticated;
grant execute on function pg_temp.check(boolean, text) to authenticated;
-- يرجع true لو الاستعلام اترفض بـinsufficient_privilege.
create or replace function pg_temp.denied(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when insufficient_privilege then return true; end $$;
grant execute on function pg_temp.denied(text) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set QUIET 0

-- كل عمود ميزانية مقفول، لبالغ وقاصر، وباقي الأعمدة (id, country...) مقروءة.
select pg_temp.who(:k);
select pg_temp.check(pg_temp.denied('select monthly_limit from public.zad_users where id = ''00000000-0000-0000-0000-0000000000d1'''),
  'minor: cannot read monthly_limit off their own zad_users row');
select pg_temp.check(pg_temp.denied('select budget from public.zad_users'), 'minor: cannot read budget');
select pg_temp.check(pg_temp.denied('select emergency_fund_balance from public.zad_users'), 'minor: cannot read emergency_fund_balance');
select pg_temp.check(pg_temp.denied('select cycle_start_day from public.zad_users'), 'minor: cannot read cycle_start_day');
select pg_temp.check(pg_temp.denied('select * from public.zad_users'), 'minor: select * is refused too');
select pg_temp.check((select count(*) from (select id, country from public.zad_users where id = '00000000-0000-0000-0000-0000000000d1') x) = 1,
  'minor: still reads the non-budget columns of their own row');
select pg_temp.check((select count(*) from public.zad_user_budget) = 0, 'minor: zad_user_budget is blind to them');

select pg_temp.who(:b);
select pg_temp.check(pg_temp.denied('select monthly_limit from public.zad_users'), 'adult: cannot read monthly_limit off zad_users either');
select pg_temp.check(pg_temp.denied('select travel_budget from public.zad_users'), 'adult: cannot read travel_budget off zad_users');
select pg_temp.check((select monthly_limit from public.zad_user_budget where user_id = :b) = 3000, 'adult: reads their limit through zad_user_budget');
-- الدوال invoker لسه شغالة للبالغ بعد الـrevoke.
select pg_temp.check((public.zad_budget_state(:b) ->> 'monthly_limit')::numeric = 3000, 'adult: zad_budget_state still works');
select pg_temp.check((select count(*) from public.zad_budget_period(now(), :b)) = 1, 'adult: zad_budget_period still works');
select pg_temp.check((public.zad_brain_self_review(:b) ->> 'velocity_checked') is not null, 'adult: zad_brain_self_review still works');

select pg_temp.who(:a);
select pg_temp.check((public.zad_budget_state(:k) ->> 'monthly_limit')::numeric = 50, 'guardian: reads the child budget through the state function');
select pg_temp.check((select monthly_limit from public.zad_user_budget where user_id = :k) = 50, 'guardian: reads the child row in zad_user_budget');

-- الكتابة من الباب (owner) والمراية شغالين بعد الـrevoke.
reset role;
update public.zad_users set monthly_limit = 4242 where id = :b;
select pg_temp.check((select monthly_limit from public.zad_user_budget where user_id = :b) = 4242, 'mirror still follows zad_users writes');
select pg_temp.who(:b);
select pg_temp.check((public.zad_budget_state(:b) ->> 'monthly_limit')::numeric = 4242, 'adult sees the new limit through the state function');
reset role;
\echo budget_columns_revoked: all checks passed
