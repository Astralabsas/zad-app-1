-- «فرد العيلة مش باين باسمه» (٢٠٢٦-١٢-٠٣): من غير اسم مكتوب، الإنشاء والانضمام كانوا بيخزنوا «رب الأسرة» / «فرد من العيلة»
-- في alias ومابيبصوش على zad_users.name، وكل الشاشات بتعرض alias. دلوقتي: المكتوب، وإلا اسم الحساب، وإلا الاسم العام.
-- التعريفين منسوخين من الحي (زي 20260921130000)، والتغيير في سطر الـalias بس. الصلاحيات بتفضل زي ما هي مع create or replace.

create or replace function public.zad_create_family(p_alias text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_family uuid;
  v_member uuid;
  v_code text;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if exists (select 1 from public.family_members where user_id = v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'already_in_family');
  end if;

  v_code := public.zad_family_new_invite_code();
  insert into public.family_groups (invite_code, created_by)
  values (v_code, v_uid)
  returning id into v_family;

  insert into public.family_members (family_id, user_id, role, alias, zad_id)
  values (v_family, v_uid, 'admin',
          coalesce(nullif(btrim(p_alias), ''),
                   (select nullif(btrim(u.name), '') from public.zad_users u where u.id = v_uid),
                   'رب الأسرة'),
          public.zad_family_member_code())
  returning id into v_member;

  perform public.zad_inventory_backfill_on_family_join(v_family);

  return jsonb_build_object(
    'ok', true, 'family_id', v_family, 'member_id', v_member, 'invite_code', v_code);
end;
$$;

create or replace function public.zad_join_family(p_invite_code text, p_alias text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_code text;
  v_family uuid;
  v_mine record;
  v_member uuid;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  if (select count(*) from public.zad_family_join_attempts
      where user_id = v_uid and not succeeded
        and attempted_at > now() - interval '1 hour') >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'too_many_attempts');
  end if;

  -- Forgiving about how it was typed: spaces, case, a missing prefix.
  v_code := upper(regexp_replace(coalesce(p_invite_code, ''), '\s', '', 'g'));
  if v_code <> '' and v_code !~ '^ZAD-' then
    v_code := 'ZAD-' || v_code;
  end if;

  select id into v_family from public.family_groups where upper(invite_code) = v_code;
  if v_family is null then
    insert into public.zad_family_join_attempts (user_id, succeeded) values (v_uid, false);
    return jsonb_build_object('ok', false, 'reason', 'invalid_code');
  end if;

  select id, family_id into v_mine from public.family_members where user_id = v_uid;
  if v_mine.family_id = v_family then
    return jsonb_build_object(
      'ok', true, 'family_id', v_family, 'member_id', v_mine.id, 'already', true);
  end if;
  if v_mine.family_id is not null then
    return jsonb_build_object('ok', false, 'reason', 'already_in_family');
  end if;

  insert into public.family_members (family_id, user_id, role, alias, zad_id)
  values (v_family, v_uid, 'member',
          coalesce(nullif(btrim(p_alias), ''),
                   (select nullif(btrim(u.name), '') from public.zad_users u where u.id = v_uid),
                   'فرد من العيلة'),
          public.zad_family_member_code())
  returning id into v_member;
  insert into public.zad_family_join_attempts (user_id, succeeded) values (v_uid, true);

  perform public.zad_inventory_backfill_on_family_join(v_family);

  return jsonb_build_object('ok', true, 'family_id', v_family, 'member_id', v_member);
end;
$$;

-- الصفوف القديمة: الاسم العام (أو الفاضي) بس هو اللي بيتبدل باسم الحساب. أي اسم تاني اتكتب بيفضل.
update public.family_members fm
   set alias = btrim(u.name)
  from public.zad_users u
 where u.id = fm.user_id
   and nullif(btrim(u.name), '') is not null
   and coalesce(btrim(fm.alias), '') in ('', 'رب الأسرة', 'فرد من العيلة');
