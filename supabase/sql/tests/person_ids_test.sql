-- 2.3: every person column carries person_id whoever typed it, edits re-resolve, merges move chores, one weekday rule.
\set ON_ERROR_STOP on
do $$
declare
  dad uuid := '11111111-1111-1111-1111-111111111111';
  mom uuid := '22222222-2222-2222-2222-222222222222';
  fam uuid := 'ffffffff-0000-0000-0000-000000000001';
  fm_mom uuid; p_dad_gm uuid; p_mom_gm uuid; i_dad uuid; i_mom uuid; p_aunt uuid; s uuid; r jsonb; kept uuid;
begin
  insert into auth.users values (dad), (mom);
  insert into family_groups (id) values (fam);
  insert into family_members (family_id, user_id, role, alias) values (fam, dad, 'admin', 'بابا'), (fam, mom, 'member', 'ماما');
  select id into fm_mom from family_members where user_id = mom;

  -- the household rows each parent typed for the grandmother (two names, two people until the admin merges).
  insert into zad_household_members (user_id, display_name, kind) values (dad, 'تيتا', 'elder'), (mom, 'جدتي', 'elder'), (dad, 'خالتي', 'adult');
  select person_id into p_dad_gm from zad_household_members where user_id = dad and display_name = 'تيتا';
  select person_id into p_mom_gm from zad_household_members where user_id = mom and display_name = 'جدتي';
  select person_id into p_aunt from zad_household_members where user_id = dad and display_name = 'خالتي';
  if p_dad_gm is null or p_mom_gm is null or p_dad_gm = p_mom_gm then raise exception 'setup: % %', p_dad_gm, p_mom_gm; end if;

  -- writes: father's medicine and mother's medicine get person_id on insert, no backfill call.
  insert into zad_pharmacy_items (user_id, for_person) values (dad, 'تيتا') returning id into i_dad;
  insert into zad_pharmacy_items (user_id, for_person) values (mom, 'جدتي') returning id into i_mom;
  insert into zad_transactions (user_id, for_person) values (dad, 'تيتا');
  insert into zad_documents (user_id, holder) values (mom, 'جدتي');
  insert into zad_relative_care values (mom, 'جدتي');
  if (select person_id from zad_pharmacy_items where id = i_dad) <> p_dad_gm
     or (select person_id from zad_pharmacy_items where id = i_mom) <> p_mom_gm
     or (select person_id from zad_transactions where user_id = dad) <> p_dad_gm
     or (select person_id from zad_documents where user_id = mom) <> p_mom_gm
     or (select person_id from zad_relative_care where owner_id = mom) <> p_mom_gm then
    raise exception 'insert did not resolve person_id'; end if;

  -- the mother's chore about the grandmother's medicine, and a plain chore for the mother herself.
  insert into family_chores (family_id, assigned_to, title, source_kind, source_ref) values (fam, fm_mom, 'جيبي الدوا', 'medicine_refill', i_mom);
  insert into family_chores (family_id, assigned_to, title) values (fam, fm_mom, 'نضّفي');
  if (select person_id from family_chores where title = 'جيبي الدوا') <> p_mom_gm then raise exception 'medicine chore person'; end if;
  if (select person_id from family_chores where title = 'نضّفي') is distinct from (select person_id from family_members where id = fm_mom) then
    raise exception 'plain chore person'; end if;

  -- update of the text re-resolves; ambiguous or unknown text clears; same text keeps.
  update zad_pharmacy_items set for_person = 'خالتي' where id = i_dad;
  if (select person_id from zad_pharmacy_items where id = i_dad) <> p_aunt then raise exception 'update did not re-resolve'; end if;
  update zad_pharmacy_items set for_person = 'حد مش معروف' where id = i_dad;
  if (select person_id from zad_pharmacy_items where id = i_dad) is not null then raise exception 'unknown text kept an id'; end if;
  update zad_pharmacy_items set for_person = 'تيتا' where id = i_dad;
  update zad_pharmacy_items set for_person = for_person where id = i_dad;
  if (select person_id from zad_pharmacy_items where id = i_dad) <> p_dad_gm then raise exception 'back to تيتا'; end if;

  -- accepted merge suggestion: everything about the grandmother has one person_id.
  perform zad_persons_backfill(fam);
  select id into s from zad_person_merge_suggestions where household_id = fam and decided_at is null
     and p_dad_gm in (person_a, person_b) and p_mom_gm in (person_a, person_b);
  if s is null then raise exception 'no merge suggestion'; end if;
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', dad::text, true);
  r := zad_person_merge_resolve(s, true);
  reset role;
  kept := (r->>'kept_person_id')::uuid;
  if (select count(distinct person_id) from (
        select person_id from zad_pharmacy_items where for_person in ('تيتا', 'جدتي')
        union all select person_id from zad_transactions where for_person = 'تيتا'
        union all select person_id from zad_documents where holder = 'جدتي'
        union all select person_id from zad_relative_care where person = 'جدتي'
        union all select person_id from family_chores where title = 'جيبي الدوا') x) <> 1
     or (select person_id from zad_pharmacy_items where id = i_mom) <> kept then
    raise exception 'merge left several ids'; end if;

  -- weekday: Sunday(0) -> 7, Monday(1) -> 1; zones map the whole array, sorted.
  insert into zad_school_timetable (user_id, person, weekday) values (dad, 'تيتا', 0), (dad, 'تيتا', 1), (dad, 'تيتا', 6);
  if (select weekday_iso from zad_school_timetable where weekday = 0) <> 7 or (select weekday_iso from zad_school_timetable where weekday = 1) <> 1
     or (select weekday_iso from zad_school_timetable where weekday = 6) <> 6 then raise exception 'weekday_iso'; end if;
  insert into zad_family_zones (alert_days) values ('{0,1,4}');
  if (select alert_days_iso from zad_family_zones) <> '{1,4,7}'::smallint[] then raise exception 'alert_days_iso'; end if;
  update zad_school_timetable set weekday = 2 where weekday = 0;
  if not exists (select 1 from zad_school_timetable where weekday = 2 and weekday_iso = 2) then raise exception 'twin follows update'; end if;
end $$;
