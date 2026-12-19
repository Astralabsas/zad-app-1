-- 8.1: handoffs between members. Writes are service-only; across two homes only the child of an active custody schedule.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.f(n int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || n)::uuid $$;
create function pg_temp.person(n int) returns uuid language sql as $$ select id from public.zad_persons where linked_user_id = pg_temp.u(n) $$;

-- Home 1: parent 1, parent 2, shared child 3 (account), another child 4. Home 2: parent 5, who knows the child as «Yusuf».
insert into auth.users select pg_temp.u(i) from generate_series(1, 5) i;
insert into public.family_groups (id) values (pg_temp.f(1)), (pg_temp.f(2));
insert into public.family_members (family_id, user_id, role, alias) values
  (pg_temp.f(1), pg_temp.u(1), 'admin', 'P1'), (pg_temp.f(1), pg_temp.u(2), 'admin', 'P2'),
  (pg_temp.f(1), pg_temp.u(3), 'child', 'K3'), (pg_temp.f(1), pg_temp.u(4), 'child', 'K4'),
  (pg_temp.f(2), pg_temp.u(5), 'admin', 'P5');
insert into public.zad_persons (id, household_id, display_name, kind) values
  ('c0000000-0000-0000-0000-000000000001', pg_temp.f(2), 'Yusuf', 'child'),
  ('c0000000-0000-0000-0000-000000000002', pg_temp.f(2), 'Omar', 'child'),
  ('c0000000-0000-0000-0000-000000000003', pg_temp.f(1), 'Yusuf', 'child');
insert into public.zad_custody_children (id, family_a, family_b, a_member_id, b_name)
select 'd0000000-0000-0000-0000-000000000001', pg_temp.f(1), pg_temp.f(2), id, 'Yusuf'
  from public.family_members where user_id = pg_temp.u(3);
insert into public.zad_custody_schedules (child_id, status) values ('d0000000-0000-0000-0000-000000000001', 'active');

create function pg_temp.send(p_home int, p_from int, p_to int, p_subject uuid, p_cross boolean, p_domain text, p_kind text default 'reminder')
returns text language plpgsql as $$
begin
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, subject_person_id, handoff_kind, payload, cross_home_child_only)
  values (pg_temp.f(p_home), pg_temp.u(p_from), pg_temp.u(p_to), p_subject, p_kind, jsonb_build_object('domain', p_domain), p_cross);
  return 'ok';
exception when others then return sqlerrm;
end $$;

select pg_temp.check((select not enabled from public.zad_server_flags where key = 'family_mesh'), 'flag starts off');

-- Inside one home.
select pg_temp.check(pg_temp.send(1, 1, 2, null, false, 'general') = 'ok', 'parent to parent');
select pg_temp.check(pg_temp.send(1, 1, 5, null, false, 'general') = 'handoff_members_not_in_family', 'stranger to this home');
select pg_temp.check(pg_temp.send(1, 3, 1, null, false, 'money') = 'child_override_forbidden', 'child cannot push money on a parent');
select pg_temp.check(pg_temp.send(1, 3, 1, null, false, 'general', 'alarm_request') = 'child_override_forbidden', 'nor an alarm');

-- Across two homes: the shared child only, from each side's own record of the child.
select pg_temp.check(pg_temp.send(1, 1, 5, pg_temp.person(3), true, 'child_school') = 'ok', 'shared child, known by account');
select pg_temp.check(pg_temp.send(2, 5, 1, 'c0000000-0000-0000-0000-000000000001', true, 'child_school') = 'ok', 'shared child, known by name');
select pg_temp.check(pg_temp.send(1, 1, 5, pg_temp.person(4), true, 'child_school') = 'handoff_coparent_link_required', 'a sibling outside the schedule');
select pg_temp.check(pg_temp.send(2, 5, 1, 'c0000000-0000-0000-0000-000000000002', true, 'child_school') = 'handoff_coparent_link_required', 'another name');
select pg_temp.check(pg_temp.send(1, 1, 5, pg_temp.person(2), true, 'child_school') = 'handoff_coparent_link_required', 'an adult is not the subject');
select pg_temp.check(pg_temp.send(2, 5, 1, pg_temp.person(3), true, 'child_school') = 'handoff_coparent_link_required', 'the other home''s record');
select pg_temp.check(pg_temp.send(2, 5, 1, 'c0000000-0000-0000-0000-000000000003', true, 'child_school') = 'handoff_coparent_link_required', 'same name in the other home');
select pg_temp.check(pg_temp.send(1, 1, 5, null, true, 'child_school') = 'handoff_coparent_link_required', 'no subject');
select pg_temp.check(pg_temp.send(1, 1, 5, pg_temp.person(3), true, 'money') = 'cross_home_child_only_violation', 'child topics only');
update public.zad_custody_schedules set status = 'stopped';
select pg_temp.check(pg_temp.send(1, 1, 5, pg_temp.person(3), true, 'child_school') = 'handoff_coparent_link_required', 'stopped schedule');

-- A signed-in user reads its own rows and writes nothing.
select pg_temp.check((select bool_and(has_table_privilege('authenticated', 'public.zad_agent_handoffs', p) = (p = 'SELECT'))
  from unnest(array['SELECT', 'INSERT', 'UPDATE', 'DELETE']) p), 'authenticated only reads');
select pg_temp.check(not has_table_privilege('anon', 'public.zad_agent_handoffs', 'SELECT'), 'anon reads nothing');
select pg_temp.check(not has_function_privilege('authenticated', 'public.zad_handoff_are_coparents(uuid,uuid,uuid,uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.zad_handoff_is_minor(uuid,uuid)', 'EXECUTE'), 'helpers closed');
create temp table seen (who int, n bigint);
grant all on seen to authenticated;
select set_config('request.jwt.claim.sub', pg_temp.u(2)::text, false);
set role authenticated;
insert into seen select 2, count(*) from public.zad_agent_handoffs;
reset role;
select set_config('request.jwt.claim.sub', pg_temp.u(4)::text, false);
set role authenticated;
insert into seen select 4, count(*) from public.zad_agent_handoffs;
reset role;
select pg_temp.check((select n from seen where who = 2) = 1, 'a receiver sees its own');
select pg_temp.check((select n from seen where who = 4) = 0, 'an uninvolved member sees none');
