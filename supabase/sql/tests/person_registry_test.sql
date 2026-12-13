-- 2.2: one person per real human per household. Auto-merge only within one typist; across typists -> suggestion.
\set ON_ERROR_STOP on
do $$
declare
  dad uuid := '11111111-1111-1111-1111-111111111111';
  mom uuid := '22222222-2222-2222-2222-222222222222';
  kid uuid := '33333333-3333-3333-3333-333333333333';
  other uuid := '44444444-4444-4444-4444-444444444444';
  fam uuid := 'ffffffff-0000-0000-0000-000000000001';
  fam2 uuid := 'ffffffff-0000-0000-0000-000000000002';
  n int; a int; b int;
begin
  insert into auth.users values (dad), (mom), (kid), (other);
  insert into family_groups (id) values (fam), (fam2);
  -- members exist BEFORE the registry migration in prod: simulate by inserting rows the trigger also handles.
  insert into family_members (family_id, user_id, role, alias) values
    (fam, dad, 'admin', 'بابا أحمد'), (fam, mom, 'member', 'ماما سلمى'), (fam, kid, 'child', 'يوسف'),
    (fam2, other, 'admin', 'جار');

  -- every member has a person, linked.
  select count(*) into n from zad_persons where household_id = fam and linked_user_id is not null;
  if n <> 3 then raise exception 'member persons: %', n; end if;
  if exists (select 1 from family_members where person_id is null) then raise exception 'member without person'; end if;
  if (select kind from zad_persons where linked_user_id = kid) <> 'child' then raise exception 'child kind'; end if;

  -- people each parent typed.
  insert into zad_household_members (user_id, display_name, kind) values
    (dad, 'ماما فاطمة', 'elder'), (mom, 'تيتا فاطمة', 'elder'),         -- same name, different typists -> two + suggestion
    (dad, 'تيتا فاطمة', 'elder'),                                        -- same typist -> same person as dad's «ماما فاطمة"
    (dad, 'جدتي', 'elder'), (mom, 'جدتي', 'elder'),                      -- two different grandmothers
    (dad, 'ماما', 'elder'), (dad, 'أمي', 'elder'),                       -- same word, same owner -> one
    (mom, 'نبيلة', 'elder'), (dad, 'نبيلة', 'adult'),                    -- same name, different kind -> two
    (dad, 'لماما', 'elder');                                             -- «ل» + kin word is the same «ماما»
  select count(distinct person_id) into n from zad_household_members
   where user_id in (dad, mom) and display_name in ('ماما فاطمة', 'تيتا فاطمة');
  if n <> 2 then raise exception 'two typists, two fatmas, got %', n; end if;
  select count(distinct person_id) into n from zad_household_members
   where user_id = dad and display_name in ('ماما فاطمة', 'تيتا فاطمة');
  if n <> 1 then raise exception 'same typist merges, got %', n; end if;
  select count(distinct person_id) into n from zad_household_members where display_name = 'جدتي';
  if n <> 2 then raise exception 'two grandmothers got %', n; end if;
  select count(distinct person_id) into n from zad_household_members where user_id = dad and display_name in ('ماما', 'أمي', 'لماما');
  if n <> 1 then raise exception 'dad mama variants %', n; end if;
  select count(distinct person_id) into n from zad_household_members where display_name = 'نبيلة';
  if n <> 2 then raise exception 'kind separates %', n; end if;

  -- prod already had members with no person when the migration ran: the backfill must link them
  -- (it failed on prod with «cannot cast type record to family_members»).
  update family_members set person_id = null where user_id = kid;
  perform zad_persons_backfill(fam);
  if exists (select 1 from family_members where person_id is null) then raise exception 'backfill left a member without person'; end if;

  -- suggestions list the ambiguous cross-owner kin words for the admin.
  perform zad_persons_backfill(fam);
  select count(*) into n from zad_person_merge_suggestions where household_id = fam and reason = 'same_kin_word';
  if n < 1 then raise exception 'no suggestion for the two grandmothers'; end if;
  select count(*) into n from zad_person_merge_suggestions where household_id = fam and reason = 'same_name';
  if n <> 1 then raise exception 'fatma suggestion: %', n; end if;

  -- text columns resolve: dad's «ماما فاطمة» and mom's «تيتا فاطمة» -> the same id.
  insert into zad_pharmacy_items (user_id, for_person) values (dad, 'ماما فاطمة'), (mom, 'تيتا فاطمة'), (dad, 'جدتي'), (mom, 'جدتي'), (dad, 'غريبة');
  insert into zad_transactions (user_id, for_person) values (dad, 'ماما فاطمة'), (mom, 'أنا');
  insert into zad_school_timetable (user_id, person) values (mom, 'يوسف');
  insert into zad_documents (user_id, holder) values (dad, 'ماما فاطمة'), (dad, '');
  insert into zad_relative_care values (mom, 'تيتا فاطمة');
  perform zad_persons_backfill_text_columns();
  select count(distinct person_id) into n from zad_pharmacy_items where for_person in ('ماما فاطمة', 'تيتا فاطمة');
  if n <> 2 then raise exception 'pharmacy resolves to % ids', n; end if;
  if (select person_id from zad_pharmacy_items where user_id = dad and for_person = 'جدتي')
     = (select person_id from zad_pharmacy_items where user_id = mom and for_person = 'جدتي') then
    raise exception 'two grandmothers collapsed in pharmacy'; end if;
  if (select person_id from zad_pharmacy_items where for_person = 'غريبة') is not null then raise exception 'unknown guessed'; end if;
  if (select person_id from zad_transactions where user_id = mom) <> (select id from zad_persons where linked_user_id = mom) then
    raise exception '«أنا» is the owner'; end if;
  if (select person_id from zad_school_timetable) is null or (select person_id from zad_relative_care) is null
     or (select person_id from zad_documents where holder <> '') is null
     or (select person_id from zad_documents where holder = '') is not null then raise exception 'other tables'; end if;

  -- rerun changes nothing.
  select count(*) into n from zad_persons;
  a := (select count(*) from zad_person_merge_suggestions);
  b := (select count(*) from zad_person_relations);
  perform zad_persons_backfill(null); perform zad_persons_backfill_text_columns();
  if (select count(*) from zad_persons) <> n or (select count(*) from zad_person_merge_suggestions) <> a
     or (select count(*) from zad_person_relations) <> b then raise exception 'backfill is not idempotent'; end if;

  -- kin word relation recorded for the typist only.
  if not exists (select 1 from zad_person_relations r join zad_persons v on v.id = r.viewer_person_id
                  where v.linked_user_id = dad and r.relation = 'mother') then raise exception 'dad mother relation'; end if;
  if exists (select 1 from zad_person_relations r join zad_persons v on v.id = r.viewer_person_id
              where v.linked_user_id = mom and r.relation = 'mother') then raise exception 'mom has no «mother»'; end if;

  -- #1135 writes follow into the person relations, and the view shows account pairs.
  insert into zad_member_relations (owner_id, member_id, relation, label) values (dad, mom, 'wife', 'مراتي');
  if not exists (select 1 from zad_member_relations_v where owner_id = dad and member_id = mom and relation = 'wife') then
    raise exception 'view'; end if;

  -- a new household_members row gets its person by the trigger; a leaver's person is archived and scrubbed.
  insert into zad_household_members (user_id, display_name, kind) values (mom, 'ستي فاطمة', 'elder');
  if (select person_id from zad_household_members where display_name = 'ستي فاطمة')
     is distinct from (select person_id from zad_household_members where user_id = mom and display_name = 'تيتا فاطمة') then
    raise exception 'trigger resolves to mom''s own fatma'; end if;
  delete from family_members where user_id = other;
  if (select archived_at from zad_persons where household_id = fam2) is null
     or (select display_name from zad_persons where household_id = fam2) <> 'فرد سابق' then raise exception 'leaver'; end if;
end $$;

-- who can read what.
do $$
declare
  dad uuid := '11111111-1111-1111-1111-111111111111';
  kid uuid := '33333333-3333-3333-3333-333333333333';
  other uuid := '44444444-4444-4444-4444-444444444444';
  n int;
begin
  grant select on zad_persons, zad_person_relations, zad_person_merge_suggestions to authenticated;
  perform set_config('t.mom_only', (select string_agg(distinct person_id::text, ',') from zad_household_members
    where user_id = '22222222-2222-2222-2222-222222222222' and person_id is not null
      and person_id not in (select person_id from zad_household_members where user_id = dad and person_id is not null)), false);
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', kid::text, true);
  select count(*) into n from zad_persons;
  if n <> 1 or (select linked_user_id from zad_persons) <> kid then raise exception 'minor sees % persons', n; end if;
  select count(*) into n from zad_person_merge_suggestions; if n <> 0 then raise exception 'minor sees suggestions'; end if;
  perform set_config('request.jwt.claim.sub', dad::text, true);
  select count(*) into n from zad_persons; if n < 4 then raise exception 'adult sees only %', n; end if;
  -- privacy: dad sees his own typed people, never mom's (and she never dad's).
  if exists (select 1 from zad_persons where id::text = any(string_to_array(current_setting('t.mom_only'), ','))) then
    raise exception 'dad reads a person only mom typed'; end if;
  perform set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', true);
  if exists (select 1 from zad_persons where display_name in ('ماما', 'لماما', 'أمي')) then
    raise exception 'mom reads a person only dad typed'; end if;
  if not exists (select 1 from zad_persons where display_name = 'جدتي') then raise exception 'mom lost her own'; end if;
  perform set_config('request.jwt.claim.sub', dad::text, true);
  if exists (select 1 from zad_person_relations r join zad_persons v on v.id = r.viewer_person_id where v.linked_user_id is distinct from dad) then
    raise exception 'dad reads others'' labels'; end if;
  select count(*) into n from zad_person_merge_suggestions; if n < 1 then raise exception 'admin sees no suggestions'; end if;
  begin insert into zad_persons (household_id, display_name, kind) values ('ffffffff-0000-0000-0000-000000000001', 'x', 'adult');
    raise exception 'client wrote a person';
  exception when insufficient_privilege then null; end;
  reset role;
end $$;
