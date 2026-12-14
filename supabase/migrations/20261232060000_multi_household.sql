-- 2.7: a person in more than one household, in the data. The son is a member of his parents' house and of his own.
--
-- Design (data layer; the family switcher UI is a follow-up):
--  1. One family per user was a unique index (family_members_one_family_per_user) and three RPC refusals
--     (zad_create_family, zad_join_family, zad_family_join_decide: 'already_in_family'). Both go; the pair
--     (user_id, family_id) is unique instead.
--  2. A user has N memberships and exactly one HOME one: family_members.is_home, unique per user (partial index).
--     The first membership is home; a later one is not (BEFORE INSERT trigger); deleting the home one promotes another.
--  3. zad_active_family_id(user) = the home family. zad_set_home_family(family) switches it (members only).
--  4. get_my_family_ids() is unchanged: it is every membership, which is what membership policies want. Policies that
--     compare two members compare inside one family_id, so a role is always the role in THAT family: the son is a child in
--     his parents' house (they see his spending) and an admin in his own (nobody there is a child of his).
--  5. Every function that picked "my family" with `from family_members where user_id = X limit 1` (unordered, so random
--     with two rows) is rewritten in place to `order by is_home desc limit 1`: the home family. One-family users are unchanged.
--  6. Edge functions that read `.eq('user_id', id).maybeSingle()` on family_members error for a two-family user; they
--     are a follow-up (nobody has two memberships until this ships).

alter table public.family_members add column if not exists is_home boolean not null default true;

drop index if exists public.family_members_one_family_per_user;
create unique index if not exists family_members_one_home_per_user
  on public.family_members (user_id) where user_id is not null and is_home;
create unique index if not exists family_members_user_family_unique
  on public.family_members (user_id, family_id) where user_id is not null;

create or replace function public.zad_family_members_set_home()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.is_home := new.user_id is null
    or not exists (select 1 from public.family_members where user_id = new.user_id);
  return new;
end;
$$;
drop trigger if exists family_members_set_home on public.family_members;
create trigger family_members_set_home before insert on public.family_members
  for each row execute function public.zad_family_members_set_home();

create or replace function public.zad_family_members_promote_home()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.is_home and old.user_id is not null then
    update public.family_members set is_home = true
     where id = (select id from public.family_members where user_id = old.user_id order by id limit 1);
  end if;
  return null;
end;
$$;
drop trigger if exists family_members_promote_home on public.family_members;
create trigger family_members_promote_home after delete on public.family_members
  for each row execute function public.zad_family_members_promote_home();

create or replace function public.zad_active_family_id(p_user uuid default auth.uid())
returns uuid language sql stable security definer set search_path = public as $$
  -- Your own home, or anyone's for the service role (no auth.uid()): never another person's from a client.
  select family_id from public.family_members
   where user_id = p_user and (p_user = auth.uid() or auth.uid() is null) order by is_home desc limit 1;
$$;

create or replace function public.zad_set_home_family(p_family uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if not exists (select 1 from public.family_members where user_id = v_uid and family_id = p_family) then
    return jsonb_build_object('ok', false, 'reason', 'not_a_member');
  end if;
  update public.family_members set is_home = false where user_id = v_uid and is_home and family_id <> p_family;
  update public.family_members set is_home = true where user_id = v_uid and family_id = p_family;
  return jsonb_build_object('ok', true, 'family_id', p_family);
end;
$$;

revoke execute on function public.zad_active_family_id(uuid), public.zad_set_home_family(uuid) from public, anon;
grant execute on function public.zad_active_family_id(uuid), public.zad_set_home_family(uuid) to authenticated, service_role;

-- ── The three refusals, edited in place on whatever the live definition is ──
do $$
declare
  v_def text; v_new text; v_oid oid;
  e record;
begin
  for e in select * from (values
    ('zad_create_family', E'  if exists (select 1 from public.family_members where user_id = v_uid) then\n    return jsonb_build_object(''ok'', false, ''reason'', ''already_in_family'');\n  end if;\n', '', false),
    ('zad_join_family', 'select id, family_id into v_mine from public.family_members where user_id = v_uid;',
       'select id, family_id into v_mine from public.family_members where user_id = v_uid and family_id = v_family;', true),
    ('zad_family_join_decide', 'if exists (select 1 from public.family_members where user_id = v_req.user_id) then',
       'if exists (select 1 from public.family_members where user_id = v_req.user_id and family_id = v_req.family_id) then', false)
  ) as t(fn, old_txt, new_txt, required) loop
    select p.oid into v_oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = e.fn limit 1;
    if v_oid is null then
      if e.required then raise exception '% is missing', e.fn; end if;
      continue;
    end if;
    v_def := pg_get_functiondef(v_oid);
    v_new := replace(v_def, e.old_txt, e.new_txt);
    if v_new = v_def then raise exception 'one-family check not found in %', e.fn; end if;
    execute v_new;
  end loop;

  -- Every "my family" lookup that took an arbitrary row now takes the home one.
  for v_oid, v_def in
    select p.oid, pg_get_functiondef(p.oid) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prokind = 'f'
       and p.prosrc ~* 'family_members( [a-z]+)? where [a-z_.]*user_id = [a-z_.]+(\(\))? limit 1'
  loop
    execute regexp_replace(v_def, '(family_members( [a-z]+)? where [a-z_.]*user_id = [a-z_.]+(\(\))?) limit 1',
                           '\1 order by is_home desc limit 1', 'gi');
  end loop;
end $$;
