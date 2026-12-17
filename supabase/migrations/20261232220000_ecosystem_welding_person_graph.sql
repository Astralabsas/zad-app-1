-- P0: Ecosystem welding for the person graph & multi-household lookup.
-- 1. Fix public.zad_person_household(p_user uuid) to select the user's home household first
--    (`order by is_home desc, id asc limit 1`), matching 20261232060000_multi_household.sql.
-- 2. Sync zad_household_members (relation / person_id) into zad_person_relations idempotently
--    when person_id is present and the viewer's own zad_persons row exists, mapping 'spouse'
--    safely and ignoring non-mappable values without breaking existing triggers or tests.

create or replace function public.zad_person_household(p_user uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select family_id from public.family_members where user_id = p_user order by is_home desc, id asc limit 1
$$;
revoke all on function public.zad_person_household(uuid) from public, anon, authenticated;
grant execute on function public.zad_person_household(uuid) to service_role;

create or replace function public.zad_household_relation_to_person_relation(p_relation text, p_display_name text)
returns text language sql immutable set search_path = public as $$
  select case lower(btrim(coalesce(p_relation, '')))
    when 'mother' then 'mother'
    when 'father' then 'father'
    when 'brother' then 'brother'
    when 'sister' then 'sister'
    when 'son' then 'son'
    when 'daughter' then 'daughter'
    when 'wife' then 'wife'
    when 'husband' then 'husband'
    when 'grandmother' then 'grandmother'
    when 'grandfather' then 'grandfather'
    when 'grandson' then 'grandson'
    when 'granddaughter' then 'granddaughter'
    when 'uncle' then 'uncle'
    when 'aunt' then 'aunt'
    when 'cousin' then 'cousin'
    when 'other' then 'other'
    when 'spouse' then coalesce(
      case
        when public.zad_person_kin_relation(p_display_name) in ('wife', 'husband')
          then public.zad_person_kin_relation(p_display_name)
      end,
      'other'
    )
    else null
  end
$$;
revoke all on function public.zad_household_relation_to_person_relation(text, text) from public, anon, authenticated, service_role;

create or replace function public.zad_household_members_relation_to_persons()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_vp uuid;
  v_rel text;
  v_label text;
begin
  if new.archived_at is not null or new.kind = 'self' or new.person_id is null or new.relation is null then
    return null;
  end if;

  v_rel := public.zad_household_relation_to_person_relation(new.relation, new.display_name);
  if v_rel is null then
    return null;
  end if;

  select p.id into v_vp
    from public.zad_persons p
   where p.linked_user_id = new.user_id
     and p.household_id = public.zad_person_household(new.user_id)
     and p.archived_at is null
   order by p.created_at asc, p.id asc
   limit 1;

  if v_vp is null or v_vp = new.person_id then
    return null;
  end if;

  if not exists (
    select 1 from public.zad_persons p
     where p.id = new.person_id and p.archived_at is null
  ) then
    return null;
  end if;

  v_label := nullif(left(btrim(coalesce(new.display_name, '')), 40), '');

  insert into public.zad_person_relations (viewer_person_id, person_id, relation, label, source, updated_at)
  values (v_vp, new.person_id, v_rel, v_label, 'user', now())
  on conflict (viewer_person_id, person_id) do update
    set relation = case
          when excluded.relation = 'other' and public.zad_person_relations.relation in ('wife', 'husband')
            then public.zad_person_relations.relation
          else excluded.relation
        end,
        label = coalesce(excluded.label, public.zad_person_relations.label),
        source = 'user',
        updated_at = now()
    where (
      case
        when excluded.relation = 'other' and public.zad_person_relations.relation in ('wife', 'husband')
          then public.zad_person_relations.relation
        else excluded.relation
      end
    ) is distinct from public.zad_person_relations.relation
       or public.zad_person_relations.label is distinct from coalesce(excluded.label, public.zad_person_relations.label)
       or public.zad_person_relations.source is distinct from 'user';

  return null;
exception when others then
  raise warning 'zad_household_members_relation_to_persons failed: %', sqlerrm;
  return null;
end;
$$;
revoke all on function public.zad_household_members_relation_to_persons() from public, anon, authenticated, service_role;

drop trigger if exists zad_household_members_relation_to_persons on public.zad_household_members;
create trigger zad_household_members_relation_to_persons
  after insert or update of relation, person_id, display_name, archived_at
  on public.zad_household_members
  for each row
  execute function public.zad_household_members_relation_to_persons();

insert into public.zad_person_relations (viewer_person_id, person_id, relation, label, source, updated_at)
select distinct on (vp.id, h.person_id)
       vp.id,
       h.person_id,
       public.zad_household_relation_to_person_relation(h.relation, h.display_name),
       nullif(left(btrim(coalesce(h.display_name, '')), 40), ''),
       'user',
       now()
  from public.zad_household_members h
  join public.zad_persons vp
    on vp.linked_user_id = h.user_id
   and vp.household_id = public.zad_person_household(h.user_id)
   and vp.archived_at is null
  join public.zad_persons tp
    on tp.id = h.person_id
   and tp.archived_at is null
 where h.archived_at is null
   and h.kind <> 'self'
   and h.person_id is not null
   and h.relation is not null
   and h.person_id <> vp.id
   and public.zad_household_relation_to_person_relation(h.relation, h.display_name) is not null
 order by vp.id, h.person_id, h.created_at asc, h.id asc
on conflict (viewer_person_id, person_id) do nothing;
