-- 9.5 «حد غايب أو تعبان»: مهامه المفتوحة بتتوزع مؤقتاً على الباقي بموافقة، وبترجع لوحدها في ميعادها.
-- الحساب (مين ياخد إيه) في _shared/or/awayCover.ts وبيتنفذ في العقل (zad-brain/awayCoverTool.ts)؛ هنا التنفيذ كله أو ولا حاجة.
-- مفيش سبب للغياب في أي رسالة أو صف: الجدول فيه مين ورجوعه بس.
-- المستهلك: أداة cover_for_away في العقل (خلف ZAD_AWAY_COVER)، والـservice_role بس. الجدول مقفول على العملاء.
-- الرجوع: cron.unschedule('zad-away-cover-return') بيوقف الرجوع التلقائي؛ drop table public.zad_away_cover cascade + drop function
-- لـzad_away_cover_apply/end/return/release. المهام اللي اتحوّلت وقتها تفضل عند اللي خدها (zad_away_cover_end بيرجّعها قبل الحذف).

create table if not exists public.zad_away_cover (
  chore_id uuid primary key references public.family_chores(id) on delete cascade,
  family_id uuid not null,
  from_member uuid not null,
  to_member uuid not null,
  returns_at timestamptz not null,
  created_by uuid,
  created_at timestamptz not null default now()
);
alter table public.zad_away_cover enable row level security;
revoke all on public.zad_away_cover from public, anon, authenticated;

-- رجوع المهام: p_member = فرد معيّن (رجوع بدري) أو null + p_due_only (اللي ميعادها جه). المهمة بترجع بس لو لسه مفتوحة
-- وعند اللي خدها وصاحبها لسه في العيلة؛ والصف بيتمسح في كل الأحوال. مفيش auth.uid() هنا فالتريجرز بتعدّي.
create or replace function public.zad_away_cover_release(p_member uuid, p_due_only boolean)
returns integer language plpgsql security definer set search_path = public as $$
declare
  r record; v_n integer := 0;
begin
  for r in select * from public.zad_away_cover
            where (p_due_only and returns_at <= now()) or (not p_due_only and from_member = p_member)
            order by chore_id loop
    if exists (select 1 from public.family_chores c
                where c.id = r.chore_id and c.is_completed is not true and c.assigned_to = r.to_member)
       and exists (select 1 from public.family_members m where m.id = r.from_member and m.family_id = r.family_id) then
      update public.family_chores set assigned_to = r.from_member where id = r.chore_id;
      v_n := v_n + 1;
    end if;
    delete from public.zad_away_cover where chore_id = r.chore_id;
  end loop;
  return v_n;
end $$;

create or replace function public.zad_away_cover_apply(p_user uuid, p_member uuid, p_until timestamptz, p_moves jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me public.family_members%rowtype;
  v_admin boolean; v_line jsonb; v_chore uuid; v_to uuid; v_row public.family_chores%rowtype;
  v_ids uuid[] := '{}'; v_tos uuid[] := '{}'; v_i integer; v_n integer;
begin
  select * into v_me from public.family_members where user_id = p_user and is_home;
  if not found or p_member is null
     or not exists (select 1 from public.family_members where id = p_member and family_id = v_me.family_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  v_admin := v_me.role = 'admin';
  if not v_admin and v_me.id <> p_member then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  if p_until is null or p_until <= now() or p_until > now() + interval '60 days' then
    return jsonb_build_object('ok', false, 'reason', 'bad_until');
  end if;
  if p_moves is null or jsonb_typeof(p_moves) <> 'array'
     or jsonb_array_length(p_moves) = 0 or jsonb_array_length(p_moves) > 50 then
    return jsonb_build_object('ok', false, 'reason', 'bad_moves');
  end if;
  for v_line in select * from jsonb_array_elements(p_moves) loop
    begin
      v_chore := (v_line ->> 'chore_id')::uuid;
      v_to := (v_line ->> 'to_member')::uuid;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_moves');
    end;
    if v_chore is null or v_to is null or v_chore = any(v_ids) then
      return jsonb_build_object('ok', false, 'reason', 'bad_moves');
    end if;
    v_ids := v_ids || v_chore;
    v_tos := v_tos || v_to;
  end loop;

  -- فحص الكل وقفل المهام الأول؛ الكتابة بعده بس.
  for v_i in 1 .. cardinality(v_ids) loop
    select * into v_row from public.family_chores where id = v_ids[v_i] for update;
    if not found or v_row.family_id <> v_me.family_id or v_row.is_completed or v_row.assigned_to is distinct from p_member
       or v_tos[v_i] = p_member
       or not exists (select 1 from public.family_members where id = v_tos[v_i] and family_id = v_me.family_id) then
      return jsonb_build_object('ok', false, 'reason', 'stale');
    end if;
    if not v_admin and coalesce(v_row.reward_amount, 0) > 0 then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    end if;
  end loop;

  for v_i in 1 .. cardinality(v_ids) loop
    update public.family_chores set assigned_to = v_tos[v_i] where id = v_ids[v_i];
    insert into public.zad_away_cover (chore_id, family_id, from_member, to_member, returns_at, created_by)
    values (v_ids[v_i], v_me.family_id, p_member, v_tos[v_i], p_until, p_user)
    -- البديل نفسه غاب: المهمة لسه بتاعة صاحبها الأول، فأقرب ميعاد رجوع هو اللي يمشي.
    on conflict (chore_id) do update set to_member = excluded.to_member, created_by = excluded.created_by,
                                         returns_at = least(public.zad_away_cover.returns_at, excluded.returns_at);
  end loop;

  -- إشعار لكل واحد خد مهام: كام مهمة ولحد إمتى، من غير سبب.
  insert into public.app_notifications (user_id, title, message, bot_push)
  select m.user_id, 'مهام اتحوّلت لك مؤقتاً',
         t.n || ' مهمة لحد ' || to_char(p_until at time zone 'UTC', 'YYYY-MM-DD') || '، وبترجع لصاحبها لوحدها.', true
    from (select to_member, count(*) as n from public.zad_away_cover
           where chore_id = any(v_ids) group by to_member) t
    join public.family_members m on m.id = t.to_member
   where m.user_id is not null;

  v_n := cardinality(v_ids);
  return jsonb_build_object('ok', true, 'moved', v_n, 'returns_at', p_until);
end $$;

create or replace function public.zad_away_cover_end(p_user uuid, p_member uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me public.family_members%rowtype;
begin
  select * into v_me from public.family_members where user_id = p_user and is_home;
  if not found or p_member is null
     or not exists (select 1 from public.family_members where id = p_member and family_id = v_me.family_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if v_me.role <> 'admin' and v_me.id <> p_member then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  return jsonb_build_object('ok', true, 'returned', public.zad_away_cover_release(p_member, false));
end $$;

create or replace function public.zad_away_cover_return()
returns integer language sql security definer set search_path = public as $$
  select public.zad_away_cover_release(null, true);
$$;

revoke all on function public.zad_away_cover_release(uuid, boolean) from public, anon, authenticated;
revoke all on function public.zad_away_cover_apply(uuid, uuid, timestamptz, jsonb) from public, anon, authenticated;
revoke all on function public.zad_away_cover_end(uuid, uuid) from public, anon, authenticated;
revoke all on function public.zad_away_cover_return() from public, anon, authenticated;
grant execute on function public.zad_away_cover_apply(uuid, uuid, timestamptz, jsonb) to service_role;
grant execute on function public.zad_away_cover_end(uuid, uuid) to service_role;

do $cron$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'zad-away-cover-return';
    perform cron.schedule('zad-away-cover-return', '23 * * * *', 'select public.zad_away_cover_return()');
  end if;
end $cron$;
