-- 20261203070000: مكان الطفل مابيتخزنش، والنوم المتعلّم بيتمسح مرة.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.lat(p text) returns double precision language sql as $$ select last_lat from public.zad_users where id = p::uuid $$;

select pg_temp.check(pg_temp.lat('aaaaaaaa-0000-0000-0000-00000000000c') is null, 'a child''s stored point is cleared');
select pg_temp.check(pg_temp.lat('aaaaaaaa-0000-0000-0000-00000000000a') = 30.0, 'an adult keeps theirs');
select pg_temp.check((select sleep_bed is null from public.zad_users where id = 'aaaaaaaa-0000-0000-0000-00000000000c'), 'learned sleep cleared');
select pg_temp.check((select sleep_source = 'manual' from public.zad_users where id = 'aaaaaaaa-0000-0000-0000-00000000000a'), 'manual sleep kept');

update public.zad_users set last_lat = 29.9, last_lon = 31.1, last_location_at = now();
select pg_temp.check(pg_temp.lat('aaaaaaaa-0000-0000-0000-00000000000c') is null, 'a new write for a child is not stored');
select pg_temp.check(pg_temp.lat('aaaaaaaa-0000-0000-0000-00000000000a') = 29.9, 'the adult write is stored');

-- بالغ بقى طفل.
insert into public.zad_household_members values ('aaaaaaaa-0000-0000-0000-00000000000a', 'child', null);
select pg_temp.check(pg_temp.lat('aaaaaaaa-0000-0000-0000-00000000000a') is null, 'becoming a child clears the point');
select 'child_location: ok';
