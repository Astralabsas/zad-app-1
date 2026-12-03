-- مسح الحساب: بيانات المتمسح تختفي، وبيانات غيره (في نفس العيلة) تفضل زي ما هي.
-- A = أدمن بيتمسح · B = أدمن تاني في نفس العيلة · C = استرجع حسابه · D = لسه ميعاده ماجاش · E = لوحده في عيلة.
\set ON_ERROR_STOP on
begin;

create function pg_temp.u(c text) returns uuid language sql immutable as $$ select (repeat(c, 8) || '-0000-4000-8000-000000000000')::uuid $$;

insert into auth.users select pg_temp.u(c), c || '@x.test' from unnest(array['a','b','c','d','e']) c;
insert into zad_users select pg_temp.u(c) from unnest(array['a','b','c','d','e']) c;
insert into zad_account_deletions (user_id, status, purge_at) values
  (pg_temp.u('a'), 'pending', now() - interval '1 day'),
  (pg_temp.u('c'), 'cancelled', now() - interval '1 day'),
  (pg_temp.u('d'), 'pending', now() + interval '5 days'),
  (pg_temp.u('e'), 'pending', now() - interval '1 day');

-- العيلة f1 (A + B)، f2 (E وفرد من غير حساب).
insert into family_groups (id, created_by, invite_issued_by) values
  (pg_temp.u('1'), pg_temp.u('a'), pg_temp.u('a')), (pg_temp.u('2'), pg_temp.u('e'), pg_temp.u('e'));
insert into family_members (id, family_id, user_id, role, invited_by) values
  (pg_temp.u('3'), pg_temp.u('1'), pg_temp.u('a'), 'admin', null),
  (pg_temp.u('4'), pg_temp.u('1'), pg_temp.u('b'), 'admin', pg_temp.u('a')),
  (pg_temp.u('5'), pg_temp.u('2'), pg_temp.u('e'), 'admin', null),
  (pg_temp.u('6'), pg_temp.u('2'), null, 'child', pg_temp.u('e'));

-- صف لكل حساب (A..E) في الجداول البسيطة.
do $$
declare t text;
begin
  foreach t in array array['zad_transactions','zad_subscriptions','app_notifications','affiliate_clicks',
    'affiliate_catalog_requests','zad_deal_reports','zad_family_join_attempts','zad_health_daily','zad_energy_ledger',
    'zad_bandit_state','zad_bandit_shown','zad_goal_offers','zad_user_budget','zad_support_access_log'] loop
    execute format('insert into %I (user_id) select id from auth.users', t);
  end loop;
end $$;
insert into zad_support_access_log (user_id, query) values (null, 'A@x.test'), (null, 'b@x.test');
insert into zad_trash (user_id, row_data) select id, '{}' from auth.users;
insert into zad_pharmacy_items (id, user_id, name) values (pg_temp.u('7'), pg_temp.u('a'), 'دوا');

insert into zad_household_members (user_id, kind) select id, 'self' from auth.users;
insert into zad_inventory (user_id, member_id, item_name) values
  (pg_temp.u('a'), zad_self_member(pg_temp.u('a')), 'رز البيت'),
  (pg_temp.u('b'), zad_self_member(pg_temp.u('b')), 'سكر B'),
  (pg_temp.u('e'), zad_self_member(pg_temp.u('e')), 'مخزن E');
insert into zad_shopping_list (user_id, item_name) values
  (pg_temp.u('a'), 'لبن'), (pg_temp.u('a'), 'عيش'), (pg_temp.u('b'), 'عيش');

insert into chat_messages (id, family_id, sender_id, message, message_type, metadata) values
  (pg_temp.u('8'), pg_temp.u('1'), pg_temp.u('3')::text, 'من A', 'TEXT', null),
  (pg_temp.u('9'), pg_temp.u('1'), pg_temp.u('4')::text, 'من B', 'TEXT', null),
  (gen_random_uuid(), pg_temp.u('1'), 'zad_ai', 'مهمة دوا A', 'CHORE_ASSIGN', '{"chore_id":"' || pg_temp.u('f')::text || '"}'),
  (gen_random_uuid(), pg_temp.u('1'), 'zad_ai', 'رسالة زاد عامة', 'TEXT', null),
  (gen_random_uuid(), pg_temp.u('2'), pg_temp.u('5')::text, 'من E', 'TEXT', null);
insert into zad_family_message_receipts values (pg_temp.u('9'), pg_temp.u('a'), pg_temp.u('1')), (pg_temp.u('9'), pg_temp.u('b'), pg_temp.u('1'));
insert into zad_sos_acks values (pg_temp.u('9'), pg_temp.u('a'), pg_temp.u('1')), (pg_temp.u('9'), pg_temp.u('b'), pg_temp.u('1'));

insert into family_chores (id, family_id, assigned_to, title, completed_by, assigned_by, reward_paid_to, source_kind, source_ref) values
  (pg_temp.u('f'), pg_temp.u('1'), pg_temp.u('4'), 'هات دوا A', null, null, null, 'medicine_refill', pg_temp.u('7')),
  (gen_random_uuid(), pg_temp.u('1'), pg_temp.u('3'), 'مهمة A', null, pg_temp.u('4'), null, null, null),
  (gen_random_uuid(), pg_temp.u('1'), pg_temp.u('4'), 'مهمة B', pg_temp.u('a'), pg_temp.u('3'), pg_temp.u('3'), null, null);
insert into family_goals (family_id) values (pg_temp.u('1')), (pg_temp.u('2'));
insert into shared_grocery_list (family_id, added_by, item_name) values
  (pg_temp.u('1'), pg_temp.u('a'), 'طلب A'), (pg_temp.u('1'), pg_temp.u('b'), 'طلب B'), (pg_temp.u('2'), pg_temp.u('e'), 'طلب E');
insert into family_school_timetable (family_id, member_id) values (pg_temp.u('1'), pg_temp.u('3')), (pg_temp.u('1'), pg_temp.u('4'));
insert into family_pending_invites (family_id, invited_by) values (pg_temp.u('1'), pg_temp.u('a')), (pg_temp.u('1'), pg_temp.u('b'));
insert into zad_family_links (family_id, other_family_id, status, invited_by, accepted_by) values
  (pg_temp.u('1'), pg_temp.u('2'), 'active', pg_temp.u('a'), pg_temp.u('e')),
  (pg_temp.u('1'), null, 'pending', pg_temp.u('a'), null);
insert into zad_family_zones (family_id, member_id, created_by) values
  (pg_temp.u('1'), pg_temp.u('c'), pg_temp.u('a')),  -- منطقة لطفل عملها A: تتنقل لـB
  (pg_temp.u('1'), pg_temp.u('a'), pg_temp.u('b'));  -- منطقة على A نفسه: تتمسح
insert into zad_guardian_proposals (decided_by) values (pg_temp.u('a'));
insert into zad_backup.family_members_20261102 select id from auth.users;
insert into zad_backup.family_groups_20261102 values (pg_temp.u('1'), pg_temp.u('a'));

insert into storage.objects values
  ('avatars', pg_temp.u('a') || '/avatar.jpg'), ('avatars', pg_temp.u('b') || '/avatar.jpg'),
  ('family-chat', pg_temp.u('1') || '/' || pg_temp.u('a') || '/x.jpg'),
  ('family-chat', pg_temp.u('1') || '/' || pg_temp.u('b') || '/y.jpg'),
  ('avatars', pg_temp.u('c') || '/avatar.jpg'), ('avatars', pg_temp.u('d') || '/avatar.jpg'),
  ('zad-flyers', pg_temp.u('a') || '/z.jpg');

select set_config('zad.delete_context', '', true);
do $$
declare n int;
begin
  -- قبل المسح: مفيش ملفات تتمسح.
  assert (select count(*) from zad_purged_storage_objects()) = 0, 'nothing purged yet';
  n := zad_purge_due_accounts();
  assert n = 2, 'purged A and E only, got ' || n || ': ' ||
    coalesce((select string_agg(last_error, '; ') from zad_account_deletions where last_error is not null), '');
end $$;

do $$
declare t text; n int; a uuid := pg_temp.u('a'); b uuid := pg_temp.u('b');
begin
  assert (select array_agg(id order by id) from auth.users) = array[b, pg_temp.u('c'), pg_temp.u('d')], 'auth users';
  assert (select count(*) from zad_users) = 3, 'zad_users';

  foreach t in array array['zad_transactions','zad_subscriptions','app_notifications','affiliate_clicks',
    'affiliate_catalog_requests','zad_deal_reports','zad_family_join_attempts','zad_health_daily','zad_energy_ledger',
    'zad_bandit_state','zad_bandit_shown','zad_goal_offers','zad_user_budget','zad_support_access_log','zad_trash'] loop
    execute format('select count(*) from %I where user_id in ($1, $2)', t) into n using a, pg_temp.u('e');
    assert n = 0, 'left behind in ' || t;
    execute format('select count(distinct user_id) from %I where user_id is not null', t) into n;
    assert n = 3, 'others lost rows in ' || t || ': ' || n;
  end loop;
  assert not exists (select 1 from zad_support_access_log where lower(query) = 'a@x.test'), 'support query by email';
  assert exists (select 1 from zad_support_access_log where query = 'b@x.test'), 'other support query';

  -- البيت المشترك انتقل لـB، ومكرر المشتريات المفتوح اتمسح مرة واحدة بس.
  assert (select count(*) from zad_inventory where user_id = b and family_id = pg_temp.u('1')
            and member_id = zad_self_member(b)) = 2, 'pantry handed to B';
  assert (select count(*) from zad_inventory) = 2, 'E pantry gone';
  assert (select array_agg(item_name order by item_name) from zad_shopping_list where user_id = b) = array['عيش','لبن'], 'shopping';
  assert (select count(*) from zad_shopping_list) = 2, 'no purged shopping rows left';

  assert (select array_agg(message order by message) from chat_messages) = array['رسالة زاد عامة','من B'], 'chat';
  assert (select array_agg(user_id) from zad_family_message_receipts) = array[b], 'receipts';
  assert (select array_agg(user_id) from zad_sos_acks) = array[b], 'sos acks';

  assert (select array_agg(title) from family_chores) = array['مهمة B'], 'chores';
  assert exists (select 1 from family_chores where completed_by is null and assigned_by is null and reward_paid_to is null
                 and assigned_to = pg_temp.u('4')), 'chore refs nulled';
  assert (select count(*) from family_goals) = 1, 'goals: only the dead family';
  assert (select array_agg(item_name order by item_name) from shared_grocery_list) = array['طلب A','طلب B'], 'family list kept';
  assert (select added_by from shared_grocery_list where item_name = 'طلب A') is null, 'added_by nulled';
  assert (select added_by from shared_grocery_list where item_name = 'طلب B') = b, 'B untouched';
  assert (select array_agg(member_id) from family_school_timetable) = array[pg_temp.u('4')], 'timetable';
  assert (select array_agg(invited_by) from family_pending_invites) = array[b], 'invites';

  assert (select array_agg(id) from family_groups) = array[pg_temp.u('1')], 'family with accounts stays, the other goes';
  assert (select created_by is null and invite_issued_by is null from family_groups), 'family refs nulled';
  assert (select array_agg(id) from family_members) = array[pg_temp.u('4')], 'members';
  assert (select invited_by is null and role = 'admin' from family_members), 'B stays admin';
  assert not exists (select 1 from zad_family_links), 'link of the dead family goes with it';
  assert (select count(*) from zad_family_zones) = 1, 'zones';
  assert (select created_by = b and member_id = pg_temp.u('c') from zad_family_zones), 'child zone reassigned';
  assert (select decided_by from zad_guardian_proposals) is null, 'proposal ref';
  assert (select count(*) from zad_backup.family_members_20261102) = 3, 'backup rows';
  assert (select created_by from zad_backup.family_groups_20261102) is null, 'backup creator';

  -- التخزين: ملفات المتمسحين بس، في الدلوين بتوع العملاء.
  assert (select array_agg(s.name order by s.bucket_id) from zad_purged_storage_objects() s)
       = array[a || '/avatar.jpg', pg_temp.u('1') || '/' || a || '/x.jpg'], 'storage list';

  assert (select array_agg(status order by user_id) from zad_account_deletions)
       = array['purged','cancelled','pending','purged'], 'statuses';
  assert zad_purge_due_accounts() = 0, 'second run is a no-op';
end $$;

rollback;

-- رابط شغال بين بيتين فيهم حسابات: يفضل بعد مسح صاحب الدعوة.
begin;
insert into auth.users (id) values ('aaaaaaaa-0000-4000-8000-000000000000'), ('bbbbbbbb-0000-4000-8000-000000000000');
insert into family_groups (id) values ('11111111-0000-4000-8000-000000000000'), ('22222222-0000-4000-8000-000000000000');
insert into family_members (family_id, user_id, role) values
  ('11111111-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-000000000000', 'admin'),
  ('11111111-0000-4000-8000-000000000000', 'bbbbbbbb-0000-4000-8000-000000000000', 'member'),
  ('22222222-0000-4000-8000-000000000000', null, 'admin');
insert into zad_family_links (family_id, other_family_id, status, invited_by, accepted_by) values
  ('11111111-0000-4000-8000-000000000000', '22222222-0000-4000-8000-000000000000', 'active',
   'aaaaaaaa-0000-4000-8000-000000000000', null),
  ('11111111-0000-4000-8000-000000000000', null, 'pending', 'aaaaaaaa-0000-4000-8000-000000000000', null);
insert into zad_account_deletions (user_id, status, purge_at) values ('aaaaaaaa-0000-4000-8000-000000000000', 'pending', now());
do $$ begin
  assert zad_purge_due_accounts() = 1, coalesce((select last_error from zad_account_deletions), 'not purged');
  assert (select count(*) = 1 and bool_and(status = 'active' and invited_by is null) from zad_family_links), 'active link stays';
end $$;
rollback;
\echo account_purge_test: ok
