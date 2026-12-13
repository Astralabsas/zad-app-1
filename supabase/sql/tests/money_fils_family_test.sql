-- 1.7: family challenge/chore rewards keep fils for 3-decimal currencies. After: events_ledger chain, family_buttons_scaffold,
-- 20261129050000, 20261231100000, money_fils_family_scaffold, 20261231998000, then this file.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b');
insert into public.zad_users (id, name, currency) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'كويتي', 'KWD'),
  ('aaaaaaaa-0000-0000-0000-00000000000b', 'مصري', 'EGP');
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-00000000000f'), ('f0000000-0000-0000-0000-0000000000a0');
insert into public.family_members (id, family_id, user_id, role, alias) values
  ('a1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000f', 'aaaaaaaa-0000-0000-0000-00000000000a', 'admin', 'كويتي'),
  ('a1000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-0000000000a0', 'aaaaaaaa-0000-0000-0000-00000000000b', 'admin', 'مصري');

select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000a"}', false);
select pg_temp.check((public.zad_commit_my_intent('family.challenge_added', 'fils:1',
  '{"challenge_type":"weekly","family_id":"f0000000-0000-0000-0000-00000000000f","title":"kwd","target_amount":500.125,"reward_amount":2.375,"start_date":"2026-11-28T00:00:00Z","end_date":"2026-12-05T00:00:00Z"}') ->> 'ok')::boolean, 'kwd challenge added');
select pg_temp.check((select reward_amount = 2.375 and target_amount = 500.125 from public.family_financial_challenges where title = 'kwd'), 'KWD keeps 3 decimals');

select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000b"}', false);
select pg_temp.check((public.zad_commit_my_intent('family.challenge_added', 'fils:2',
  '{"challenge_type":"weekly","family_id":"f0000000-0000-0000-0000-0000000000a0","title":"egp","target_amount":500.125,"reward_amount":2.375,"start_date":"2026-11-28T00:00:00Z","end_date":"2026-12-05T00:00:00Z"}') ->> 'ok')::boolean, 'egp challenge added');
select pg_temp.check((select reward_amount = 2.38 and target_amount = 500.13 from public.family_financial_challenges where title = 'egp'), 'EGP still rounds to 2 decimals');
select 'money_fils_family OK';
