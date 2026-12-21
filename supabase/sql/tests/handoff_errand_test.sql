-- م١.٤: the errand kind is accepted; an unknown kind is still refused.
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

select pg_temp.check(pg_temp.send(1, 1, 2, null, false, 'reminder', 'errand') = 'ok', 'errand between two members of one home is accepted');
select pg_temp.check(pg_temp.send(1, 1, 2, null, false, 'reminder', 'bogus') <> 'ok', 'an unknown kind is still refused');
select pg_temp.check(pg_temp.send(1, 1, 2, null, false, 'reminder', 'coparent_sync') = 'ok', 'old kinds still accepted');
\echo 'handoff_errand_test: all checks passed'
