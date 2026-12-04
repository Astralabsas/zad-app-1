-- Item 48 (Ramadan): one household suhoor time, written through the door (suhoor.time_set), and a fit check that answers
-- with names only. A member's bedtime or appointment never leaves the function: the caller learns at most
-- «this time does not suit X». The phone sends Fajr rounded down to 15 minutes, never a position; a child account sends nothing.

create table if not exists public.family_suhoor (
  family_id uuid primary key references public.family_groups(id) on delete cascade,
  suhoor_time time not null check (suhoor_time between time '00:30' and time '07:00'),
  updated_at timestamptz not null default now()
);
alter table public.family_suhoor enable row level security;
revoke all on public.family_suhoor from anon, authenticated;
grant select on public.family_suhoor to authenticated;
drop policy if exists family_suhoor_read on public.family_suhoor;
create policy family_suhoor_read on public.family_suhoor for select to authenticated
  using (family_id in (select m.family_id from public.family_members m where m.user_id = (select auth.uid())));

create or replace function public.zad_intent_suhoor(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $fn$
declare
  v_me public.family_members%rowtype;
  v_text text := nullif(p_payload ->> 'time', '');
  v_before time;
  v_time time;
begin
  if p_kind <> 'suhoor.time_set' then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  select * into v_me from public.family_members where user_id = p_uid order by created_at, id limit 1;
  if v_me.id is null then
    return jsonb_build_object('ok', false, 'reason', 'not_in_family');
  end if;
  if v_me.role = 'child' then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  select suhoor_time into v_before from public.family_suhoor where family_id = v_me.family_id for update;
  if v_text is null then
    delete from public.family_suhoor where family_id = v_me.family_id;
  else
    if v_text !~ '^0[0-7]:[0-5][0-9]$' or v_text::time not between time '00:30' and time '07:00' then
      return jsonb_build_object('ok', false, 'reason', 'bad_time');
    end if;
    v_time := v_text::time;
    insert into public.family_suhoor (family_id, suhoor_time) values (v_me.family_id, v_time)
    on conflict (family_id) do update set suhoor_time = excluded.suhoor_time, updated_at = now();
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_me.family_id,
    'payload', jsonb_build_object('row_id', v_me.family_id, 'before', v_before, 'after', v_time));
end $fn$;
revoke all on function public.zad_intent_suhoor(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- A time does not suit a member who would be woken within 3 hours of their usual bedtime, or who has an appointment from
-- 60 minutes before it to 45 minutes after. Members with no sleep window are counted, not guessed.
create or replace function public.zad_suhoor_fit(p_day date, p_fajr time)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $fn$
declare
  v_uid uuid := auth.uid();
  v_me public.family_members%rowtype;
  v_saved time;
  v_options jsonb;
  v_unknown int;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select * into v_me from public.family_members where user_id = v_uid order by created_at, id limit 1;
  if v_me.id is null or v_me.role = 'child' or public.zad_is_minor_user(v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  -- Whole quarters in a plausible dawn, and near today: the answer is not a probe of anyone's day.
  if p_fajr is null or p_day is null or p_fajr not between time '02:00' and time '07:00'
     or extract(minute from p_fajr)::int % 15 <> 0 or extract(second from p_fajr) <> 0
     or p_day not between current_date - 1 and current_date + 2 then
    return jsonb_build_object('ok', false, 'reason', 'bad_time');
  end if;
  select suhoor_time into v_saved from public.family_suhoor where family_id = v_me.family_id;

  with members as (
    select m.user_id, coalesce(nullif(btrim(m.alias), ''), '؟') as name, u.sleep_bed,
           public.zad_market_timezone(u.country) as tz
      from public.family_members m
      join public.zad_users u on u.id = m.user_id
     where m.family_id = v_me.family_id
  ), times as (
    select p_fajr - make_interval(mins => g) as t from generate_series(30, 90, 15) g
    union
    select v_saved where v_saved < p_fajr
  ), unsuited as (
    select t.t, m.name
      from times t cross join members m
     where (m.sleep_bed is not null
            and mod((extract(epoch from (t.t - m.sleep_bed))::int / 60) + 1440, 1440) < 180)
        or exists (
             select 1 from public.zad_appointments a
              cross join lateral (select a.starts_at at time zone m.tz as at) l
             where a.user_id = m.user_id and a.status = 'upcoming'
               and l.at::date <= p_day
               and (a.recurrence = 'daily'
                    or (a.recurrence = 'once' and l.at::date = p_day)
                    or (a.recurrence = 'weekly' and extract(isodow from l.at) = extract(isodow from p_day)))
               and (p_day + l.at::time) between (p_day + t.t) - interval '60 minutes' and (p_day + t.t) + interval '45 minutes')
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'time', to_char(t.t, 'HH24:MI'),
           'not_suited', coalesce((select jsonb_agg(x.name order by x.name) from unsuited x where x.t = t.t), '[]'::jsonb))
         order by t.t), '[]'::jsonb) into v_options
    from times t;

  select count(*) into v_unknown
    from public.family_members m join public.zad_users u on u.id = m.user_id
   where m.family_id = v_me.family_id and u.sleep_bed is null;

  return jsonb_build_object(
    'ok', true,
    'suhoor_time', to_char(v_saved, 'HH24:MI'),
    'options', v_options,
    -- fewest unsuited, then the closest to Fajr
    'suggested', (select o ->> 'time' from jsonb_array_elements(v_options) o
                   where (o ->> 'time')::time between p_fajr - interval '90 minutes' and p_fajr - interval '30 minutes'
                   order by jsonb_array_length(o -> 'not_suited'), (o ->> 'time') desc limit 1),
    'unknown', v_unknown);
end $fn$;
revoke all on function public.zad_suhoor_fit(date, time) from public, anon;
grant execute on function public.zad_suhoor_fit(date, time) to authenticated;

-- The door and its mobile wrapper learn the new domain by editing their latest definitions (as 20261215000100 did).
do $patch$
declare
  v_def text;
  v_new text;
begin
  v_def := pg_get_functiondef('public.zad_commit_intent(jsonb)'::regprocedure);
  if position('zad_intent_suhoor' in v_def) = 0 then
    v_new := replace(v_def, 'split_part(v_kind, ''.'', 1) not in (', 'split_part(v_kind, ''.'', 1) not in (''suhoor'', ');
    v_new := replace(v_new, 'if split_part(v_kind, ''.'', 1) = ''inventory'' then',
      'if split_part(v_kind, ''.'', 1) = ''suhoor'' then' || chr(10) ||
      '      v_res := public.zad_intent_suhoor(v_uid, v_kind, v_payload, v_occurred);' || chr(10) ||
      '    elsif split_part(v_kind, ''.'', 1) = ''inventory'' then');
    if position('not in (''suhoor'', ' in v_new) = 0 or position('zad_intent_suhoor' in v_new) = 0 then
      raise exception 'zad_commit_intent: anchor not found for the suhoor domain';
    end if;
    execute v_new;
  end if;

  v_def := pg_get_functiondef('public.zad_commit_my_intent(text, text, jsonb, timestamptz, text)'::regprocedure);
  if position('suhoor.time_set' in v_def) = 0 then
    v_new := replace(v_def, 'p_kind not in (', 'p_kind not in (''suhoor.time_set'', ');
    if position('suhoor.time_set' in v_new) = 0 then
      raise exception 'zad_commit_my_intent: anchor not found for the suhoor kind';
    end if;
    execute v_new;
  end if;
end $patch$;
