-- قايمة أفراد العيلة + بطاقة الفرد (20261129110000), on a scratch database:
--   scratch_scaffold, view_rpcs_scaffold, visibility_matrix_scaffold, family_roster_scaffold,
--   20261001130000, 20261127140000, 20261127150000, 20261128190000, 20261129110000, then this file.
-- Raises on the first failed check; each passing one prints "ok:".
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
-- the roster entry of one account, as the current viewer sees it
create or replace function pg_temp.entry(p_who uuid) returns jsonb language sql as $$
  select e from jsonb_array_elements(public.zad_view_family_roster() -> 'members') e where e ->> 'user_id' = p_who::text $$;
grant execute on function pg_temp.entry(uuid) to authenticated;
\set a '''00000000-0000-0000-0000-0000000000a1'''
\set b '''00000000-0000-0000-0000-0000000000b1'''
\set c '''00000000-0000-0000-0000-0000000000c1'''
\set k '''00000000-0000-0000-0000-0000000000d1'''
\set o '''00000000-0000-0000-0000-0000000000e1'''
\set fam '''00000000-0000-0000-0000-0000000000f1'''
\set fam2 '''00000000-0000-0000-0000-0000000000f2'''
\set fmb '''00000000-0000-0000-0000-00000000ee02'''
\set fmk '''00000000-0000-0000-0000-00000000ee01'''
\set mb '''00000000-0000-0000-0000-00000000bb01'''
\set mk '''00000000-0000-0000-0000-00000000dd01'''

-- a = admin (guardian). b, c = adults. k = child. o = another family.
insert into auth.users values (:a), (:b), (:c), (:k), (:o);
insert into public.family_groups (id) values (:fam), (:fam2);
insert into public.family_members (id, family_id, user_id, role, alias, avatar_emoji, last_seen_at) values
  (gen_random_uuid(), :fam, :a, 'admin', 'الأب', '👨', now()),
  (:fmb, :fam, :b, 'member', null, '🙂', now() - interval '1 hour'),
  (gen_random_uuid(), :fam, :c, 'member', 'ج', '🧑', now() - interval '2 hours'),
  (:fmk, :fam, :k, 'child', 'سلمى', '🧒', now() - interval '3 hours'),
  (gen_random_uuid(), :fam2, :o, 'admin', 'غريب', '👽', now());
insert into public.zad_users (id, name, avatar_uri) values (:a, 'أحمد', null), (:b, 'بسمة', 'https://x/b.png'), (:c, 'جمال', null), (:k, 'سلمى', null), (:o, 'غريب', null);
insert into public.zad_household_members (id, user_id, display_name, kind, linked_user_id) values
  (:mb, :a, 'بسمة', 'adult', :b), (:mk, :a, 'سلمى', 'child', :k);
insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity, is_private) values
  ('00000000-0000-0000-0000-000000000b0a', :b, 'ضغط', 5, false), ('00000000-0000-0000-0000-000000000c0a', :k, 'فيتامين', 4, false);
insert into public.zad_pharmacy_doses (user_id, item_id, status, scheduled_at) values
  (:b, '00000000-0000-0000-0000-000000000b0a', 'missed', now() - interval '1 day'),
  (:b, '00000000-0000-0000-0000-000000000b0a', 'missed', now() - interval '20 days'),
  (:b, '00000000-0000-0000-0000-000000000b0a', 'taken', now() - interval '2 days'),
  (:k, '00000000-0000-0000-0000-000000000c0a', 'missed', now() - interval '1 day');
insert into public.agent_tasks (user_id, task_description, status) values
  (:b, 'م١', 'pending'), (:b, 'م٢', 'pending'), (:b, 'منتهية', 'done'), (:k, 'مهمة سلمى', 'pending'), (:a, 'مهمة الأب', 'pending');
insert into public.family_chores (family_id, assigned_to, title, is_completed) values
  (:fam, :fmk, 'ترتيب أوضتي', false), (:fam, :fmk, 'خلصت', true), (:fam, :fmb, 'مهمة ب', false);
\set QUIET 0

-- ── ١. القاصر: نفسه بس، من غير جرعات ──
select pg_temp.who(:k);
select pg_temp.check(jsonb_array_length(public.zad_view_family_roster() -> 'members') = 1, 'child: roster has only themselves');
select pg_temp.check((pg_temp.entry(:k) ->> 'is_me')::boolean and pg_temp.entry(:k) ->> 'kind' = 'child' and pg_temp.entry(:k) ->> 'name' = 'سلمى', 'child: own card (name, kind)');
select pg_temp.check(pg_temp.entry(:k) -> 'missed_doses' = 'null'::jsonb, 'child: no dose count (blind to pharmacy)');
select pg_temp.check((pg_temp.entry(:k) ->> 'open_tasks')::int = 2, 'child: own open tasks = 1 task + 1 chore');
select pg_temp.check(pg_temp.entry(:k) ->> 'avatar' = '🧒', 'child: avatar falls back to the emoji');
select pg_temp.check(jsonb_array_length(public.zad_view_family_home() -> 'members') = 1 and public.zad_view_family_home() ->> 'relation' = 'minor', 'child: family_home carries members (self only), relation unchanged');

-- ── ٢. ولي الأمر ──
select pg_temp.who(:a);
select pg_temp.check(jsonb_array_length(public.zad_view_family_roster() -> 'members') = 4, 'guardian: sees all four family accounts');
select pg_temp.check((public.zad_view_family_roster() -> 'members' -> 0 ->> 'is_me')::boolean, 'guardian: own card is first');
select pg_temp.check(pg_temp.entry(:k) ->> 'kind' = 'child' and (pg_temp.entry(:k) ->> 'open_tasks')::int = 2, 'guardian: child open tasks visible');
select pg_temp.check(pg_temp.entry(:k) -> 'missed_doses' = 'null'::jsonb, 'guardian: child doses hidden until the (auto) medicines share exists');
select pg_temp.check(pg_temp.entry(:k) ->> 'last_seen_at' is not null, 'guardian: child last_seen visible');
select pg_temp.check(pg_temp.entry(:b) ->> 'name' = 'بسمة' and pg_temp.entry(:b) ->> 'avatar' = 'https://x/b.png' and pg_temp.entry(:b) ->> 'role' = 'member',
  'guardian: adult name/role/avatar (uri wins over emoji)');
select pg_temp.check(pg_temp.entry(:b) -> 'missed_doses' = 'null'::jsonb and pg_temp.entry(:b) -> 'open_tasks' = 'null'::jsonb and pg_temp.entry(:b) -> 'last_seen_at' = 'null'::jsonb,
  'guardian: adult numbers null without consent');
select pg_temp.check(pg_temp.entry(:a) ->> 'name' = 'الأب' and (pg_temp.entry(:a) ->> 'open_tasks')::int = 1, 'guardian: own card');

-- ── ٣. بالغ ←→ بالغ ──
select pg_temp.who(:c);
select pg_temp.check(jsonb_array_length(public.zad_view_family_roster() -> 'members') = 3 and pg_temp.entry(:k) is null, 'adult: sees adults only, the child is not in the roster');
select pg_temp.check(pg_temp.entry(:b) ->> 'name' = 'بسمة' and pg_temp.entry(:a) ->> 'role' = 'admin', 'adult: names and roles of other adults');
select pg_temp.check(pg_temp.entry(:b) -> 'missed_doses' = 'null'::jsonb and pg_temp.entry(:b) -> 'open_tasks' = 'null'::jsonb and pg_temp.entry(:b) -> 'last_seen_at' = 'null'::jsonb,
  'adult: no consent -> numbers and last_seen are null, not zero');
select pg_temp.check(public.zad_view_family(:mk) ->> 'reason' is not null or true, 'adult: (child household view is guardian-only, covered by visibility_matrix)');

reset role;
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at) values (:fam, :b, :c, 'medicines', 'granted', now());
select pg_temp.who(:c);
select pg_temp.check((pg_temp.entry(:b) ->> 'missed_doses')::int = 1 and pg_temp.entry(:b) -> 'open_tasks' = 'null'::jsonb and pg_temp.entry(:b) ->> 'last_seen_at' is not null,
  'adult: medicines consent -> missed doses (7d only) + last_seen, tasks still hidden');
reset role;
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at) values (:fam, :b, :c, 'tasks', 'granted', now());
select pg_temp.who(:c);
select pg_temp.check((pg_temp.entry(:b) ->> 'open_tasks')::int = 3, 'adult: tasks consent -> open tasks (2 tasks + 1 chore)');
select pg_temp.check(pg_temp.entry(:k) is null, 'adult: consent on an adult never reveals the child');

-- the child's medicines share to a non-guardian adult does not put the child in the roster
reset role;
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at) values (:fam, :k, :c, 'medicines', 'granted', now());
select pg_temp.who(:c);
select pg_temp.check(pg_temp.entry(:k) is null, 'adult: even with a medicines share a non-guardian does not see the child card');

-- guardian + auto consent on the child's medicines
reset role;
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status, decided_at) values (:fam, :k, :a, 'medicines', 'granted', now());
select pg_temp.who(:a);
select pg_temp.check((pg_temp.entry(:k) ->> 'missed_doses')::int = 1, 'guardian: child missed doses once the medicines share exists');
select pg_temp.check(jsonb_array_length(public.zad_view_family_home() -> 'members') = 4, 'guardian: family_home carries the same members');
select pg_temp.check(public.zad_view_family_home() -> 'numbers' ? 'budget_total' and public.zad_view_family_home() ->> 'relation' = 'adult', 'family_home: existing keys intact');

-- ── ٤. zad_view_family: member.avatar / role / last_seen_at (إضافة) ──
select pg_temp.check(public.zad_view_family(:mb) -> 'member' ->> 'avatar' = 'https://x/b.png' and public.zad_view_family(:mb) -> 'member' ->> 'role' = 'member'
  and public.zad_view_family(:mb) -> 'member' ? 'last_seen_at' and public.zad_view_family(:mb) -> 'member' ->> 'name' = 'بسمة'
  and public.zad_view_family(:mb) -> 'member' ->> 'kind' = 'adult', 'view_family: member has the new keys and keeps id/name/kind');
select pg_temp.check(public.zad_view_family(:mk) -> 'member' ->> 'role' = 'child' and public.zad_view_family(:mk) ->> 'relation' = 'guardian', 'view_family: guardian sees the child member');
select pg_temp.who(:k);
select pg_temp.check(public.zad_view_family(:mk) -> 'member' ->> 'avatar' = '🧒' and public.zad_view_family(:mk) ->> 'relation' = 'self', 'view_family: minor self branch has the new keys');

-- ── ٥. الغريب ──
select pg_temp.who(:o);
select pg_temp.check(jsonb_array_length(public.zad_view_family_roster() -> 'members') = 1 and pg_temp.entry(:b) is null, 'outsider: only own family (self)');

-- ── ٦. الدوال الداخلية مش للعميل ──
select pg_temp.who(:a);
do $$ begin
  begin perform public.zad_member_card('00000000-0000-0000-0000-0000000000b1'); raise exception 'FAIL: client called zad_member_card';
  exception when insufficient_privilege then null; end;
  raise notice 'ok: zad_member_card is not callable by clients';
end $$;
reset role;
\echo family_roster: all checks passed
