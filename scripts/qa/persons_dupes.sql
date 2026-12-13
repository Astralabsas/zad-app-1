-- 2.2 monitoring (owner's rule): per household, persons sharing a normalized name and kind. Expect 0 rows.
-- Run after the person-registry backfill and weekly. Kin words typed by different people («ماما» of the father vs of the mother)
-- carry the typist in name_key ('kin:ماما:<user>') so they are not listed here; they sit in zad_person_merge_suggestions instead.
select household_id, name_key, kind, count(*) as persons, array_agg(id order by created_at) as ids
  from public.zad_persons
 where archived_at is null and name_key is not null and name_key not like 'kin:%'
 group by household_id, name_key, kind
having count(*) > 1;

-- Also expect 0: a household member row whose person lives in another household.
select h.id as household_member_id, h.user_id, p.household_id as person_household
  from public.zad_household_members h
  join public.zad_persons p on p.id = h.person_id
 where p.household_id is distinct from public.zad_person_household(h.user_id);

-- Information: open merge suggestions per household.
select household_id, count(*) as open_suggestions
  from public.zad_person_merge_suggestions where decided_at is null group by household_id order by 2 desc;
