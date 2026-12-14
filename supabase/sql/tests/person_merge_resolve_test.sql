-- 2.2 slice 2: the household admin merges or keeps apart suggested duplicate people.
\set ON_ERROR_STOP on
do $$
declare
  adm uuid := '11111111-1111-1111-1111-111111111111';
  mem uuid := '22222222-2222-2222-2222-222222222222';
  fam uuid := 'ffffffff-0000-0000-0000-000000000001';
  p_adm uuid; p_mem uuid;
  old_p uuid := 'aaaaaaaa-0000-0000-0000-000000000001';
  new_p uuid := 'aaaaaaaa-0000-0000-0000-000000000002';
  sep_a uuid := 'aaaaaaaa-0000-0000-0000-000000000003';
  sep_b uuid := 'aaaaaaaa-0000-0000-0000-000000000004';
  lone  uuid := 'aaaaaaaa-0000-0000-0000-000000000005';
  s_merge uuid; s_reject uuid; s_linked uuid; s_prefer uuid;
  r jsonb; n int;
begin
  insert into auth.users values (adm), (mem);
  insert into family_groups (id) values (fam);
  insert into family_members (family_id, user_id, role, alias) values (fam, adm, 'admin', 'بابا'), (fam, mem, 'member', 'ماما');
  select id into p_adm from zad_persons where linked_user_id = adm;
  select id into p_mem from zad_persons where linked_user_id = mem;

  insert into zad_persons (id, household_id, display_name, kind, created_at) values
    (old_p, fam, 'تيتا', 'elder', now() - interval '2 days'),
    (new_p, fam, 'جدتي', 'elder', now() - interval '1 day'),
    (sep_a, fam, 'خالد', 'adult', now()), (sep_b, fam, 'خالد الصغير', 'adult', now()),
    (lone, fam, 'عمو', 'adult', now() - interval '3 days');

  -- data pointing at the newer duplicate.
  insert into zad_transactions (user_id, for_person, person_id) values (adm, 'جدتي', new_p);
  insert into zad_pharmacy_items (user_id, for_person, person_id) values (adm, 'جدتي', new_p);
  insert into zad_household_members (user_id, display_name, kind) values (mem, 'جدتي', 'elder');
  update zad_household_members set person_id = new_p where user_id = mem and display_name = 'جدتي';
  -- both duplicates related to the admin (key clash), and one the other way round.
  insert into zad_person_relations (viewer_person_id, person_id, relation) values
    (p_adm, old_p, 'grandmother'), (p_adm, new_p, 'grandmother'), (new_p, p_mem, 'other'), (old_p, new_p, 'other');

  insert into zad_person_merge_suggestions (household_id, person_a, person_b, reason)
    values (fam, least(old_p, new_p), greatest(old_p, new_p), 'same_kin_word') returning id into s_merge;
  insert into zad_person_merge_suggestions (household_id, person_a, person_b, reason)
    values (fam, least(sep_a, sep_b), greatest(sep_a, sep_b), 'same_name') returning id into s_reject;
  insert into zad_person_merge_suggestions (household_id, person_a, person_b, reason)
    values (fam, least(p_adm, p_mem), greatest(p_adm, p_mem), 'same_name') returning id into s_linked;
  insert into zad_person_merge_suggestions (household_id, person_a, person_b, reason)
    values (fam, least(lone, p_mem), greatest(lone, p_mem), 'same_name') returning id into s_prefer;

  set local role authenticated;

  -- the list: the admin sees the open ones with names, a member sees none.
  perform set_config('request.jwt.claim.sub', mem::text, true);
  if zad_person_merge_open() <> '[]'::jsonb then raise exception 'member sees the list'; end if;
  perform set_config('request.jwt.claim.sub', adm::text, true);
  r := zad_person_merge_open();
  if jsonb_array_length(r) <> 4 or not exists (select 1 from jsonb_array_elements(r) e where e->>'name_a' = 'تيتا' or e->>'name_b' = 'تيتا') then
    raise exception 'open list: %', r; end if;

  -- a non-admin is refused, and nothing changes.
  perform set_config('request.jwt.claim.sub', mem::text, true);
  begin
    perform zad_person_merge_resolve(s_merge, true);
    raise exception 'non-admin merged';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claim.sub', adm::text, true);
  -- reject: marked kept_separate, both persons untouched.
  r := zad_person_merge_resolve(s_reject, false);
  if r->>'status' <> 'kept_separate' then raise exception 'reject: %', r; end if;
  reset role;
  if (select decision from zad_person_merge_suggestions where id = s_reject) <> 'kept_separate'
     or (select decided_at from zad_person_merge_suggestions where id = s_reject) is null
     or exists (select 1 from zad_persons where id in (sep_a, sep_b) and archived_at is not null) then
    raise exception 'reject state'; end if;
  if (select decided_at from zad_person_merge_suggestions where id = s_merge) is not null then raise exception 'non-admin changed it'; end if;
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', adm::text, true);
  if jsonb_array_length(zad_person_merge_open()) <> 3 then raise exception 'decided one still listed'; end if;
  reset role;

  -- accept: older kept, newer archived, everything repointed, relation clash resolved.
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', adm::text, true);
  r := zad_person_merge_resolve(s_merge, true);
  if r->>'status' <> 'merged' or (r->>'kept_person_id')::uuid <> old_p or (r->>'dropped_person_id')::uuid <> new_p then
    raise exception 'accept: %', r; end if;
  reset role;
  if (select person_id from zad_transactions where user_id = adm) <> old_p then raise exception 'transaction not repointed'; end if;
  if (select person_id from zad_pharmacy_items where user_id = adm) <> old_p then raise exception 'pharmacy not repointed'; end if;
  if (select person_id from zad_household_members where user_id = mem and display_name = 'جدتي') <> old_p then
    raise exception 'household row not repointed'; end if;
  if (select archived_at from zad_persons where id = new_p) is null then raise exception 'duplicate not archived'; end if;
  if (select archived_at from zad_persons where id = old_p) is not null then raise exception 'kept is archived'; end if;
  if exists (select 1 from zad_person_relations where viewer_person_id = new_p or person_id = new_p) then raise exception 'relations still on dropped'; end if;
  select count(*) into n from zad_person_relations where viewer_person_id = p_adm and person_id = old_p;
  if n <> 1 then raise exception 'relation clash: %', n; end if;
  if not exists (select 1 from zad_person_relations where viewer_person_id = old_p and person_id = p_mem) then raise exception 'relation moved'; end if;
  if exists (select 1 from zad_person_relations where viewer_person_id = person_id) then raise exception 'self relation'; end if;
  if (select decision from zad_person_merge_suggestions where id = s_merge) <> 'merged' then raise exception 'merge decision'; end if;

  -- second call (even with the opposite answer) changes nothing.
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', adm::text, true);
  r := zad_person_merge_resolve(s_merge, false);
  if r->>'status' <> 'merged' or (r->>'already')::boolean is not true then raise exception 'not idempotent: %', r; end if;
  reset role;
  if (select archived_at from zad_persons where id = old_p) is not null then raise exception 'idempotent call changed data'; end if;

  -- two accounts are never merged.
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', adm::text, true);
  begin
    perform zad_person_merge_resolve(s_linked, true);
    raise exception 'merged two linked persons' using errcode = 'XX999';
  exception when sqlstate 'P0001' then null; end;
  -- the person with the account is kept even if newer.
  r := zad_person_merge_resolve(s_prefer, true);
  if (r->>'kept_person_id')::uuid <> p_mem or (r->>'dropped_person_id')::uuid <> lone then raise exception 'linked not kept: %', r; end if;
  reset role;
  if (select decided_at from zad_person_merge_suggestions where id = s_linked) is not null then raise exception 'linked suggestion decided'; end if;
  if (select linked_user_id from zad_persons where id = p_mem) <> mem or exists (select 1 from zad_persons where id in (p_adm, p_mem) and archived_at is not null) then raise exception 'link lost'; end if;
end $$;
