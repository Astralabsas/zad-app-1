-- 2.2 سجل أشخاص واحد للبيت (عقد: docs/agent/design/2.1-person-household.md). شريحة ١: بيانات بس، من غير تغيير في الواجهة.
-- الأب والأم كل واحد عنده «نسخته» من الجدة في zad_household_members؛ هنا الشخص الحقيقي صف واحد في zad_persons لكل بيت.
-- قاعدة الدمج (نفس تطبيع normalizeForPerson + ما فوقه):
--   * الدمج التلقائي جوه نفس اللي كتب بس (name_key فيه صاحب الصف): «ماما» و«أمي» و«لماما» عند الأب شخص واحد، و«ماما فاطمة»
--     و«تيتا فاطمة» عند نفس الشخص واحدة. بين اتنين مختلفين (اسم علم أو كلمة قرابة، «تيتا فاطمة» عند الأب وعند الأم ممكن تكون
--     جدتين) بيفضلوا شخصين وبيتسجل اقتراح في zad_person_merge_suggestions للأدمن.
--   * خصوصية: صفوف zad_household_members خاصة بصاحبها؛ شخص من غير حساب مقروء لصاحب الصف اللي بيشاور عليه بس.
-- مابنمسحش ولا نغيّر: النص القديم (for_person وغيره) باقي، وzad_member_relations (#1135) شغال زي ما هو.
-- الرجوع: الجداول والأعمدة الجديدة مالهاش قارئ في الكود القديم. drop للجدولين والعمود person_id والتريجرات آمن.

-- ── التطبيع ─────────────────────────────────────────────────────────────────

create or replace function public.zad_person_norm(p_text text)
returns text language sql immutable set search_path = public as $$
  select btrim(regexp_replace(
    translate(lower(regexp_replace(coalesce(p_text, ''), '[ً-ْـ]', '', 'g')), 'أإآىة', 'ااايه'),
    '\s+', ' ', 'g'))
$$;

-- الكلمة الواحدة ⇐ صلة القرابة الموحّدة (نفس KIN في zad-brain/shared.ts بعد التطبيع).
create or replace function public.zad_person_kin_canon(p_word text)
returns text language sql immutable set search_path = public as $$
  select case
    when p_word in ('ماما','مامتي','امي','والدتي','الوالده','mama','mom','mum','mother') then 'ماما'
    when p_word in ('بابا','باباي','ابويا','ابوي','ابي','والدي','الوالد','papa','dad','father') then 'بابا'
    when p_word in ('تيتا','ستي','جدتي','نانا','grandma') then 'تيتا'
    when p_word in ('جدو','جدي','grandpa') then 'جدو'
    when p_word in ('مراتي','زوجتي','المدام','wife') then 'مراتي'
    when p_word in ('جوزي','زوجي','husband') then 'جوزي'
  end
$$;

-- الكلمات بعد التطبيع وشيل «ل» الجر قدام صلة القرابة («لماما»، «ل ماما»)، أو null لو «أنا»/فاضي.
create or replace function public.zad_person_tokens(p_text text)
returns text[] language plpgsql immutable set search_path = public as $$
declare
  t text := public.zad_person_norm(p_text);
  w text[];
begin
  if t = '' or t in ('انا','لي','ليا','نفسي','me','myself') then return null; end if;
  w := string_to_array(t, ' ');
  if w[1] = 'ل' and array_length(w, 1) > 1 and public.zad_person_kin_canon(w[2]) is not null then
    w := w[2:array_length(w, 1)];
  elsif length(w[1]) > 1 and left(w[1], 1) = 'ل' and public.zad_person_kin_canon(substr(w[1], 2)) is not null then
    w[1] := substr(w[1], 2);
  end if;
  return w;
end;
$$;

-- «ماما» لوحدها ⇒ 'ماما'. أي حاجة تانية (اسم علم، أو صلة + اسم) ⇒ null.
create or replace function public.zad_person_kin_word(p_text text)
returns text language sql immutable set search_path = public as $$
  select case when array_length(w, 1) = 1 then public.zad_person_kin_canon(w[1]) end
  from (select public.zad_person_tokens(p_text) as w) x
$$;

-- مفتاح المقارنة: صلة لوحدها ⇒ الصلة الموحّدة؛ صلة + اسم ⇒ الاسم؛ غير كده ⇒ النص المطبّع؛ «أنا»/فاضي ⇒ null.
create or replace function public.zad_person_key(p_text text)
returns text language plpgsql immutable set search_path = public as $$
declare w text[] := public.zad_person_tokens(p_text);
begin
  if w is null then return null; end if;
  if public.zad_person_kin_canon(w[1]) is not null then
    if array_length(w, 1) = 1 then return public.zad_person_kin_canon(w[1]); end if;
    return array_to_string(w[2:array_length(w, 1)], ' ');
  end if;
  return array_to_string(w, ' ');
end;
$$;

-- الصلة اللي الكلمة الأولى بتقولها (للعلاقات): ماما→mother ...
create or replace function public.zad_person_kin_relation(p_text text)
returns text language sql immutable set search_path = public as $$
  select case public.zad_person_kin_canon(w[1])
    when 'ماما' then 'mother' when 'بابا' then 'father' when 'تيتا' then 'grandmother'
    when 'جدو' then 'grandfather' when 'مراتي' then 'wife' when 'جوزي' then 'husband' end
  from (select public.zad_person_tokens(p_text) as w) x
$$;

-- ── الجداول ─────────────────────────────────────────────────────────────────

create table if not exists public.zad_persons (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.family_groups(id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 60),
  kind text not null check (kind in ('adult', 'child', 'elder')),
  birth_year integer check (birth_year is null or birth_year between 1900 and 2100),
  linked_user_id uuid references auth.users(id) on delete set null,
  name_key text,
  created_at timestamptz not null default now(),
  archived_at timestamptz
);
create unique index if not exists zad_persons_one_per_account
  on public.zad_persons (household_id, linked_user_id) where linked_user_id is not null;
-- شخص من غير حساب: نفس المفتاح والنوع في البيت مرة واحدة.
create unique index if not exists zad_persons_one_per_name
  on public.zad_persons (household_id, name_key, kind)
  where linked_user_id is null and archived_at is null and name_key is not null;
create index if not exists zad_persons_household on public.zad_persons (household_id);

alter table public.family_members add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
alter table public.zad_household_members add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
create index if not exists zad_household_members_person on public.zad_household_members (person_id) where person_id is not null;

alter table public.zad_transactions add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
alter table public.zad_pharmacy_items add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
alter table public.zad_school_timetable add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
alter table public.zad_documents add column if not exists person_id uuid references public.zad_persons(id) on delete set null;
alter table public.zad_relative_care add column if not exists person_id uuid references public.zad_persons(id) on delete set null;

create table if not exists public.zad_person_relations (
  viewer_person_id uuid not null references public.zad_persons(id) on delete cascade,
  person_id uuid not null references public.zad_persons(id) on delete cascade,
  relation text not null check (relation in (
    'mother','father','brother','sister','son','daughter','wife','husband',
    'grandmother','grandfather','grandson','granddaughter','uncle','aunt','cousin','other')),
  label text,
  source text not null default 'user' check (source in ('user', 'inferred')),
  updated_at timestamptz not null default now(),
  primary key (viewer_person_id, person_id),
  check (viewer_person_id <> person_id)
);

create table if not exists public.zad_person_merge_suggestions (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.family_groups(id) on delete cascade,
  person_a uuid not null references public.zad_persons(id) on delete cascade,
  person_b uuid not null references public.zad_persons(id) on delete cascade,
  reason text not null,
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decision text check (decision is null or decision in ('merged', 'kept_separate')),
  check (person_a < person_b),
  unique (person_a, person_b)
);

-- ── من يقرأ ─────────────────────────────────────────────────────────────────

-- بالغ في البيت يقرأ كل أشخاصه؛ القاصر (role child) نفسه بس.
create or replace function public.zad_person_reader(p_household uuid, p_linked uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.family_members m
     where m.family_id = p_household and m.user_id = auth.uid()
       and (m.role <> 'child' or p_linked = auth.uid()))
$$;
revoke all on function public.zad_person_reader(uuid, uuid) from public, anon;
grant execute on function public.zad_person_reader(uuid, uuid) to authenticated, service_role;

create or replace function public.zad_person_is_me(p_person uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.zad_persons p where p.id = p_person and p.linked_user_id = auth.uid())
$$;
revoke all on function public.zad_person_is_me(uuid) from public, anon;
grant execute on function public.zad_person_is_me(uuid) to authenticated, service_role;

-- شخص من غير حساب: اللي كتبه (صف zad_household_members غير مؤرشف بيشاور عليه) بس.
create or replace function public.zad_person_typed_by_me(p_person uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.zad_household_members h
                  where h.person_id = p_person and h.user_id = (select auth.uid()) and h.archived_at is null)
$$;
revoke all on function public.zad_person_typed_by_me(uuid) from public, anon;
grant execute on function public.zad_person_typed_by_me(uuid) to authenticated, service_role;

alter table public.zad_persons enable row level security;
revoke all on public.zad_persons from anon, authenticated;
grant select on public.zad_persons to authenticated;
grant all on public.zad_persons to service_role;
drop policy if exists persons_select on public.zad_persons;
create policy persons_select on public.zad_persons for select to authenticated
  using (
    (linked_user_id is not null and public.zad_person_reader(household_id, linked_user_id))
    or (linked_user_id is null and public.zad_person_typed_by_me(id)));

alter table public.zad_person_relations enable row level security;
revoke all on public.zad_person_relations from anon, authenticated;
grant select on public.zad_person_relations to authenticated;
grant all on public.zad_person_relations to service_role;
drop policy if exists person_relations_select on public.zad_person_relations;
create policy person_relations_select on public.zad_person_relations for select to authenticated
  using (public.zad_person_is_me(viewer_person_id));

alter table public.zad_person_merge_suggestions enable row level security;
revoke all on public.zad_person_merge_suggestions from anon, authenticated;
grant select on public.zad_person_merge_suggestions to authenticated;
grant all on public.zad_person_merge_suggestions to service_role;
drop policy if exists person_merge_select on public.zad_person_merge_suggestions;
create policy person_merge_select on public.zad_person_merge_suggestions for select to authenticated
  using (public.zad_is_family_admin(household_id));

-- شكل #1135 على الأشخاص (حسابات بس). security_invoker: نفس سياسة القراية.
create or replace view public.zad_member_relations_v with (security_invoker = true) as
  select v.linked_user_id as owner_id, p.linked_user_id as member_id,
         r.relation, r.label, r.source, r.updated_at
    from public.zad_person_relations r
    join public.zad_persons v on v.id = r.viewer_person_id
    join public.zad_persons p on p.id = r.person_id
   where v.linked_user_id is not null and p.linked_user_id is not null;
revoke all on public.zad_member_relations_v from anon;
grant select on public.zad_member_relations_v to authenticated, service_role;

-- ── الحل: عضو ⇐ شخص، صف بيت ⇐ شخص، نص ⇐ شخص ─────────────────────────────────

create or replace function public.zad_person_for_member(p_member public.family_members)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_id uuid;
  v_name text := coalesce(nullif(btrim(left(btrim(p_member.alias), 60)), ''), 'فرد من العيلة');
  v_default boolean := coalesce(btrim(p_member.alias), '') in ('', 'رب الأسرة', 'فرد من العيلة');
begin
  if p_member.person_id is not null then return p_member.person_id; end if;
  if p_member.user_id is not null then
    select id into v_id from public.zad_persons
     where household_id = p_member.family_id and linked_user_id = p_member.user_id;
    if v_id is not null then return v_id; end if;
  end if;
  insert into public.zad_persons (household_id, display_name, kind, birth_year, linked_user_id, name_key)
  values (p_member.family_id, v_name,
          case when p_member.role = 'child' then 'child' when p_member.member_kind = 'elder' then 'elder' else 'adult' end,
          p_member.birth_year, p_member.user_id,
          case when v_default then null else public.zad_person_key(p_member.alias) end)
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.zad_person_for_member(public.family_members) from public, anon, authenticated;

create or replace function public.zad_person_household(p_user uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select family_id from public.family_members where user_id = p_user order by id limit 1
$$;
revoke all on function public.zad_person_household(uuid) from public, anon, authenticated;

-- صف zad_household_members ⇐ شخصه (وبينشئه لو شخص من غير حساب جديد).
create or replace function public.zad_person_for_household_row(p_row public.zad_household_members)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_fm public.family_members%rowtype;
  v_h uuid;
  v_id uuid;
  v_key text;
  v_kin text;
  v_nk text;
begin
  if p_row.archived_at is not null then return p_row.person_id; end if;
  if p_row.family_member_id is not null then
    select * into v_fm from public.family_members where id = p_row.family_member_id;
    if found then return v_fm.person_id; end if;
  end if;
  v_h := public.zad_person_household(p_row.user_id);
  if v_h is null then return null; end if;
  if p_row.kind = 'self' then
    select id into v_id from public.zad_persons where household_id = v_h and linked_user_id = p_row.user_id;
    return v_id;
  end if;
  if p_row.linked_user_id is not null then
    select id into v_id from public.zad_persons where household_id = v_h and linked_user_id = p_row.linked_user_id;
    if v_id is not null then return v_id; end if;
  end if;
  v_key := public.zad_person_key(p_row.display_name);
  if v_key is null then
    select id into v_id from public.zad_persons where household_id = v_h and linked_user_id = p_row.user_id;
    return v_id;
  end if;
  v_kin := public.zad_person_kin_word(p_row.display_name);
  v_nk := case when v_kin is not null then 'kin:' || v_kin || ':' else 'name:' || v_key || ':' end || p_row.user_id::text;
  select id into v_id from public.zad_persons
   where household_id = v_h and name_key = v_nk and kind = p_row.kind
     and linked_user_id is null and archived_at is null;
  if v_id is not null then return v_id; end if;
  insert into public.zad_persons (household_id, display_name, kind, birth_year, name_key)
  values (v_h, left(btrim(p_row.display_name), 60), p_row.kind, p_row.birth_year, v_nk)
  on conflict (household_id, name_key, kind) where linked_user_id is null and archived_at is null and name_key is not null
  do nothing
  returning id into v_id;
  if v_id is null then
    select id into v_id from public.zad_persons
     where household_id = v_h and name_key = v_nk and kind = p_row.kind
       and linked_user_id is null and archived_at is null;
  end if;
  return v_id;
end;
$$;
revoke all on function public.zad_person_for_household_row(public.zad_household_members) from public, anon, authenticated;

-- نص حر («ماما فاطمة») بتاع [p_owner] ⇐ شخص، أو null لو مش واضح (أكتر من واحد أو مفيش).
create or replace function public.zad_person_resolve_text(p_owner uuid, p_text text)
returns uuid language plpgsql stable security definer set search_path = public as $$
declare
  v_h uuid := public.zad_person_household(p_owner);
  v_key text;
  v_ids uuid[];
begin
  if v_h is null or nullif(btrim(coalesce(p_text, '')), '') is null then return null; end if;
  v_key := public.zad_person_key(p_text);
  if v_key is null then
    return (select id from public.zad_persons where household_id = v_h and linked_user_id = p_owner);
  end if;
  select array_agg(distinct person_id) into v_ids from public.zad_household_members
   where user_id = p_owner and archived_at is null and person_id is not null
     and public.zad_person_key(display_name) = v_key;
  if array_length(v_ids, 1) = 1 then return v_ids[1]; end if;
  -- شخص بحساب اسمه (alias) نفس المفتاح. الأشخاص من غير حساب بتوع كاتبهم بس (فوق).
  if public.zad_person_kin_word(p_text) is not null then return null; end if;
  select array_agg(id) into v_ids from public.zad_persons
   where household_id = v_h and name_key = v_key and linked_user_id is not null and archived_at is null;
  if array_length(v_ids, 1) = 1 then return v_ids[1]; end if;
  return null;
end;
$$;
revoke all on function public.zad_person_resolve_text(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_person_resolve_text(uuid, text) to service_role;

-- ── التريجرات ───────────────────────────────────────────────────────────────

create or replace function public.zad_family_members_person_before()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.person_id := public.zad_person_for_member(new);
  return new;
end;
$$;
revoke all on function public.zad_family_members_person_before() from public, anon, authenticated;
drop trigger if exists family_members_person_before on public.family_members;
create trigger family_members_person_before before insert on public.family_members
  for each row execute function public.zad_family_members_person_before();

create or replace function public.zad_family_members_person_after()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' then
    update public.zad_persons p
       set display_name = coalesce(nullif(btrim(left(btrim(new.alias), 60)), ''), p.display_name),
           kind = case when new.role = 'child' then 'child' when new.member_kind = 'elder' then 'elder' else 'adult' end,
           birth_year = new.birth_year
     where p.id = new.person_id;
    return null;
  end if;
  -- عضو جديد: صفوفه اللي كتبها قبل ما يدخل البيت تتحل.
  begin
    perform public.zad_persons_backfill(new.family_id);
  exception when others then
    raise warning 'zad_persons_backfill failed for family %: %', new.family_id, sqlerrm;
  end;
  return null;
end;
$$;
revoke all on function public.zad_family_members_person_after() from public, anon, authenticated;
drop trigger if exists family_members_person_after_ins on public.family_members;
create trigger family_members_person_after_ins after insert on public.family_members
  for each row execute function public.zad_family_members_person_after();
drop trigger if exists family_members_person_after_upd on public.family_members;
create trigger family_members_person_after_upd after update of alias, role, member_kind, birth_year on public.family_members
  for each row when (new.person_id is not null) execute function public.zad_family_members_person_after();

-- الخروج: الشخص بيتأرشف والاسم وسنة الميلاد بيتمسحوا (زي zad_family_persons_left). البيانات اللي عليه بتفضل بالـid.
create or replace function public.zad_family_members_person_left()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update public.zad_persons
     set archived_at = coalesce(archived_at, now()), display_name = 'فرد سابق', birth_year = null,
         linked_user_id = null, name_key = null
   where id = old.person_id;
  return old;
end;
$$;
revoke all on function public.zad_family_members_person_left() from public, anon, authenticated;
drop trigger if exists family_members_person_left on public.family_members;
create trigger family_members_person_left before delete on public.family_members
  for each row execute function public.zad_family_members_person_left();

create or replace function public.zad_household_members_person()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.archived_at is not null then return new; end if;
  if tg_op = 'UPDATE' and new.person_id is not null
     and new.display_name is not distinct from old.display_name and new.kind is not distinct from old.kind
     and new.family_member_id is not distinct from old.family_member_id
     and new.linked_user_id is not distinct from old.linked_user_id then
    return new;
  end if;
  new.person_id := coalesce(public.zad_person_for_household_row(new), new.person_id);
  return new;
end;
$$;
revoke all on function public.zad_household_members_person() from public, anon, authenticated;
drop trigger if exists zad_household_members_person on public.zad_household_members;
create trigger zad_household_members_person before insert or update of display_name, kind, family_member_id, linked_user_id, archived_at
  on public.zad_household_members for each row execute function public.zad_household_members_person();

-- زامن #1135: كتابة zad_member_relations بتتعكس على zad_person_relations.
create or replace function public.zad_member_relations_to_persons()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_vp uuid; v_p uuid; v_row public.zad_member_relations;
begin
  v_row := case when tg_op = 'DELETE' then old else new end;
  select p.id into v_vp from public.zad_persons p
   where p.linked_user_id = v_row.owner_id and p.household_id = public.zad_person_household(v_row.owner_id);
  select p.id into v_p from public.zad_persons p
   where p.linked_user_id = v_row.member_id and p.household_id = public.zad_person_household(v_row.owner_id);
  if v_vp is null or v_p is null then return null; end if;
  if tg_op = 'DELETE' then
    delete from public.zad_person_relations where viewer_person_id = v_vp and person_id = v_p;
  else
    insert into public.zad_person_relations (viewer_person_id, person_id, relation, label, source, updated_at)
    values (v_vp, v_p, new.relation, new.label, new.source, new.updated_at)
    on conflict (viewer_person_id, person_id) do update
      set relation = excluded.relation, label = excluded.label, source = excluded.source, updated_at = excluded.updated_at;
  end if;
  return null;
exception when others then
  raise warning 'zad_member_relations_to_persons failed: %', sqlerrm;
  return null;
end;
$$;
revoke all on function public.zad_member_relations_to_persons() from public, anon, authenticated;
drop trigger if exists member_relations_to_persons on public.zad_member_relations;
create trigger member_relations_to_persons after insert or update or delete on public.zad_member_relations
  for each row execute function public.zad_member_relations_to_persons();

-- ── الملء (idempotent؛ p_household null = كل البيوت) ────────────────────────────

create or replace function public.zad_persons_backfill(p_household uuid default null)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_fm public.family_members;           -- typed: a plain record does not cast to a table row type
  v_hm public.zad_household_members;
  v_id uuid;
begin
  -- ١) شخص لكل عضو.
  for v_fm in select m.* from public.family_members m
            where m.family_id is not null and m.person_id is null
              and (p_household is null or m.family_id = p_household) loop
    v_id := public.zad_person_for_member(v_fm);
    update public.family_members set person_id = v_id where id = v_fm.id;
  end loop;

  -- ٢) صفوف البيت: «أنا» والمتزامنين والمربوطين بعضو ثم الناس من غير حساب (بالدمج).
  for v_hm in select h.* from public.zad_household_members h
            where h.archived_at is null and h.person_id is null
              and (p_household is null or public.zad_person_household(h.user_id) = p_household)
            order by (h.kind = 'self') desc, (h.family_member_id is not null) desc, h.created_at, h.id loop
    v_id := public.zad_person_for_household_row(v_hm);
    if v_id is not null then
      update public.zad_household_members set person_id = v_id where id = v_hm.id;
    end if;
  end loop;

  -- ٣) نفس الاسم أو كلمة القرابة من اتنين مختلفين: يتسجلوا للأدمن يدمجهم بإيده لو هما نفس الشخص.
  insert into public.zad_person_merge_suggestions (household_id, person_a, person_b, reason)
  select a.household_id, a.id, b.id,
         case when split_part(a.name_key, ':', 1) = 'kin' then 'same_kin_word' else 'same_name' end
    from public.zad_persons a
    join public.zad_persons b
      on b.household_id = a.household_id and b.kind = a.kind and a.id < b.id
     and split_part(a.name_key, ':', 1) = split_part(b.name_key, ':', 1)
     and split_part(a.name_key, ':', 2) = split_part(b.name_key, ':', 2)
     and split_part(a.name_key, ':', 3) <> split_part(b.name_key, ':', 3)
   where split_part(a.name_key, ':', 1) in ('kin', 'name')
     and a.archived_at is null and b.archived_at is null
     and a.linked_user_id is null and b.linked_user_id is null
     and (p_household is null or a.household_id = p_household)
  on conflict (person_a, person_b) do nothing;

  -- ٤) علاقات #1135 (حسابات) وعلاقات من كلمة القرابة نفسها.
  insert into public.zad_person_relations (viewer_person_id, person_id, relation, label, source, updated_at)
  select vp.id, p.id, mr.relation, mr.label, mr.source, mr.updated_at
    from public.zad_member_relations mr
    join public.zad_persons vp on vp.linked_user_id = mr.owner_id
    join public.zad_persons p on p.linked_user_id = mr.member_id and p.household_id = vp.household_id
   where p_household is null or vp.household_id = p_household
  on conflict (viewer_person_id, person_id) do nothing;

  insert into public.zad_person_relations (viewer_person_id, person_id, relation, label, source)
  select distinct on (vp.id, h.person_id) vp.id, h.person_id, public.zad_person_kin_relation(h.display_name),
         left(btrim(h.display_name), 40), 'inferred'
    from public.zad_household_members h
    join public.zad_persons vp on vp.linked_user_id = h.user_id and vp.household_id = public.zad_person_household(h.user_id)
   where h.archived_at is null and h.kind <> 'self' and h.family_member_id is null and h.person_id is not null
     and h.person_id <> vp.id and public.zad_person_kin_relation(h.display_name) is not null
     and (p_household is null or vp.household_id = p_household)
   order by vp.id, h.person_id, h.created_at
  on conflict (viewer_person_id, person_id) do nothing;
end;
$$;
revoke all on function public.zad_persons_backfill(uuid) from public, anon, authenticated;
grant execute on function public.zad_persons_backfill(uuid) to service_role;

-- النصوص الحرة ⇐ person_id (النص نفسه بيفضل). مرة لكل (صاحب، نص) مش لكل صف.
create or replace function public.zad_persons_backfill_text_columns()
returns void language plpgsql security definer set search_path = public as $$
begin
  drop table if exists pg_temp._pp;
  create temp table _pp (owner uuid, txt text, pid uuid) on commit drop;

  insert into _pp select owner, txt, public.zad_person_resolve_text(owner, txt) from (
    select distinct user_id as owner, for_person as txt from public.zad_transactions
     where person_id is null and nullif(btrim(for_person), '') is not null) s;
  update public.zad_transactions t set person_id = _pp.pid from _pp
   where t.person_id is null and _pp.pid is not null and t.user_id = _pp.owner and t.for_person = _pp.txt;
  truncate _pp;

  insert into _pp select owner, txt, public.zad_person_resolve_text(owner, txt) from (
    select distinct user_id as owner, for_person as txt from public.zad_pharmacy_items
     where person_id is null and nullif(btrim(for_person), '') is not null) s;
  update public.zad_pharmacy_items t set person_id = _pp.pid from _pp
   where t.person_id is null and _pp.pid is not null and t.user_id = _pp.owner and t.for_person = _pp.txt;
  truncate _pp;

  insert into _pp select owner, txt, public.zad_person_resolve_text(owner, txt) from (
    select distinct user_id as owner, person as txt from public.zad_school_timetable where person_id is null) s;
  update public.zad_school_timetable t set person_id = _pp.pid from _pp
   where t.person_id is null and _pp.pid is not null and t.user_id = _pp.owner and t.person = _pp.txt;
  truncate _pp;

  insert into _pp select owner, txt, public.zad_person_resolve_text(owner, txt) from (
    select distinct user_id as owner, holder as txt from public.zad_documents
     where person_id is null and holder <> '') s;
  update public.zad_documents t set person_id = _pp.pid from _pp
   where t.person_id is null and _pp.pid is not null and t.user_id = _pp.owner and t.holder = _pp.txt;
  truncate _pp;

  insert into _pp select owner, txt, public.zad_person_resolve_text(owner, txt) from (
    select distinct owner_id as owner, person as txt from public.zad_relative_care where person_id is null) s;
  update public.zad_relative_care t set person_id = _pp.pid from _pp
   where t.person_id is null and _pp.pid is not null and t.owner_id = _pp.owner and t.person = _pp.txt;
end;
$$;
revoke all on function public.zad_persons_backfill_text_columns() from public, anon, authenticated;
grant execute on function public.zad_persons_backfill_text_columns() to service_role;

select public.zad_persons_backfill(null);
select public.zad_persons_backfill_text_columns();
