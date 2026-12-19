-- 9.1 دورة القرار: مجلس العيلة (4.26) يقفل الحلقة. سؤال ⇒ رأي كل فرد ⇒ حسم بنصاب ⇒ «نفع؟» بعد أسبوع.
-- قاعدة الحسم بقت هنا بس (التطبيق والعقل بينادوا نفس الدوال)، والكتابة المباشرة في الجدولين اتقفلت:
-- قبلها كان أي فاتح جلسة (حتى طفل في جلسة مالية) يقدر يكتب status/verdict بإيده، وأي فرد يشوف مين اعترض.
-- المستهلك: كارت مجلس العيلة في شاشة العيلة (ورا الفلاج family_council)، وأداة family_council في العقل.
-- الرجوع: update zad_server_flags set enabled=false where key='family_council' بيخفي الكارت؛
-- cron.unschedule('zad-council-tick') بيوقف القفل التلقائي والمتابعة.

insert into public.zad_server_flags (key, enabled) values ('family_council', false) on conflict (key) do nothing;

alter table public.zad_family_council_sessions
  add column if not exists closes_at timestamptz,
  add column if not exists follow_up_sent_at timestamptz,
  add column if not exists outcome text check (outcome in ('worked', 'not_worked')),
  add column if not exists outcome_at timestamptz;

create index if not exists idx_zad_family_council_sessions_due
  on public.zad_family_council_sessions (closes_at) where status = 'open';

revoke all on public.zad_family_council_sessions, public.zad_family_council_votes from public, anon, authenticated;

create or replace function public.zad_council_home(p_uid uuid)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select family_id from public.family_members where user_id = p_uid and is_home order by family_id limit 1;
$$;

create or replace function public.zad_council_open_as(
  p_uid uuid, p_topic text, p_domain text, p_options jsonb, p_hours integer default 48)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_family uuid := public.zad_council_home(p_uid);
  v_topic text := btrim(regexp_replace(coalesce(p_topic, ''), '\s+', ' ', 'g'));
  v_domain text := lower(btrim(coalesce(nullif(btrim(p_domain), ''), 'general')));
  v_options jsonb;
  v_row public.zad_family_council_sessions;
begin
  if v_family is null then return jsonb_build_object('ok', false, 'reason', 'not_in_family'); end if;
  if length(v_topic) not between 2 and 200 then return jsonb_build_object('ok', false, 'reason', 'bad_topic'); end if;
  if length(v_domain) > 40 then return jsonb_build_object('ok', false, 'reason', 'bad_domain'); end if;
  if jsonb_typeof(p_options) is distinct from 'array' then
    return jsonb_build_object('ok', false, 'reason', 'bad_options');
  end if;
  select jsonb_agg(o order by n) into v_options from (
    select btrim(x) as o, min(i) as n from jsonb_array_elements_text(p_options) with ordinality e(x, i)
     where btrim(x) <> '' group by btrim(x)) s;
  if coalesce(jsonb_array_length(v_options), 0) not between 2 and 6
     or exists (select 1 from jsonb_array_elements_text(v_options) o where length(o) > 80) then
    return jsonb_build_object('ok', false, 'reason', 'bad_options');
  end if;
  if public.zad_council_is_protected_domain(v_domain) and public.zad_council_is_minor(v_family, p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_not_allowed');
  end if;
  perform pg_advisory_xact_lock(hashtextextended('council:' || v_family::text, 0));
  if (select count(*) from public.zad_family_council_sessions where family_id = v_family and status = 'open') >= 5 then
    return jsonb_build_object('ok', false, 'reason', 'too_many_open');
  end if;

  insert into public.zad_family_council_sessions (family_id, created_by, topic, domain, options, closes_at)
  values (v_family, p_uid, v_topic, v_domain, v_options,
          now() + make_interval(hours => least(greatest(coalesce(p_hours, 48), 1), 336)))
  returning * into v_row;

  insert into public.app_notifications (user_id, title, message)
  select m.user_id, 'مجلس العيلة محتاج رأيك', v_topic
    from public.family_members m
   where m.family_id = v_family and m.user_id is not null and m.user_id <> p_uid;

  return jsonb_build_object('ok', true, 'session_id', v_row.id, 'topic', v_row.topic, 'domain', v_row.domain,
    'options', v_row.options, 'status', v_row.status, 'closes_at', v_row.closes_at);
end $$;

create or replace function public.zad_council_vote_as(
  p_uid uuid, p_session uuid, p_option text, p_score numeric, p_veto boolean default false)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  s public.zad_family_council_sessions;
  v_score numeric := case when coalesce(p_veto, false) then -1 else coalesce(p_score, 1) end;
begin
  -- نفس القفل بتاع الحسم: صوت مايدخلش بعد ما النتيجة اتحسبت.
  select * into s from public.zad_family_council_sessions where id = p_session for update;
  if s.id is null or not exists (
    select 1 from public.family_members where family_id = s.family_id and user_id = p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if s.status <> 'open' or s.closes_at <= now() then
    return jsonb_build_object('ok', false, 'reason', 'closed');
  end if;
  if p_option is null or not (s.options ? btrim(p_option)) then
    return jsonb_build_object('ok', false, 'reason', 'bad_option');
  end if;
  if v_score = 'NaN'::numeric or v_score not between -1 and 1 then
    return jsonb_build_object('ok', false, 'reason', 'bad_score');
  end if;
  if coalesce(p_veto, false) and public.zad_council_is_protected_domain(s.domain)
     and public.zad_council_is_minor(s.family_id, p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'minor_veto');
  end if;
  insert into public.zad_family_council_votes (session_id, family_id, voter_id, option, score, veto)
  values (s.id, s.family_id, p_uid, btrim(p_option), v_score, coalesce(p_veto, false))
  on conflict (session_id, voter_id, option) do update set score = excluded.score, veto = excluded.veto;
  return jsonb_build_object('ok', true, 'session_id', s.id, 'option', btrim(p_option),
    'score', v_score, 'veto', coalesce(p_veto, false));
end $$;

-- الحسم: نصاب، وأوزان ثابتة (مفيش وزن بييجي من اللي بينادي)، وميزان عدل.
-- * الفلوس والصحة: رأي بالغين اتنين لو البيت فيه بالغين اتنين بحساب، ولي الأمر وزنه ٢ والقاصر ٠٫٥ ومالوش فيتو.
-- * غيرهم: رأي فردين لو البيت فيه فردين بحساب، ولي الأمر ١٫٥. واللي القرار جه عكس رغبته في آخر ٩٠ يوم وزنه بيزيد
--   ٠٫٢٥ عن كل مرة (بحد ٠٫٥). مش في الفلوس والصحة.
-- * اختيار عليه فيتو بيخرج. ومفيش قرار لو أحسن اختيار مجموعه صفر أو أقل، أو تعادل تام.
create or replace function public.zad_council_settle(p_session uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  s public.zad_family_council_sessions;
  v_protected boolean;
  v_need integer;
  v_have integer;
  v_best record;
  v_ties integer;
  v_unhappy jsonb;
  v_verdict jsonb;
begin
  select * into s from public.zad_family_council_sessions where id = p_session for update;
  if s.id is null then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if s.status = 'resolved' then
    return jsonb_build_object('ok', true, 'already', true, 'option', s.verdict ->> 'option');
  end if;
  if s.status <> 'open' then return jsonb_build_object('ok', false, 'reason', 'closed'); end if;
  v_protected := public.zad_council_is_protected_domain(s.domain);

  select least(2, count(distinct m.user_id)) into v_need from public.family_members m
   where m.family_id = s.family_id and m.user_id is not null
     and not (v_protected and public.zad_council_is_minor(s.family_id, m.user_id));
  select count(distinct v.voter_id) into v_have from public.zad_family_council_votes v
    join public.family_members m on m.family_id = s.family_id and m.user_id = v.voter_id
   where v.session_id = s.id
     and not (v_protected and public.zad_council_is_minor(s.family_id, v.voter_id));
  if v_have < greatest(v_need, 1) then
    return jsonb_build_object('ok', false, 'reason', 'need_votes', 'have', v_have, 'need', greatest(v_need, 1));
  end if;

  -- صوت اللي ساب العيلة مابيتحسبش (الربط بـfamily_members).
  with voters as (
    select m.user_id as uid, public.zad_council_is_minor(s.family_id, m.user_id) as minor,
           lower(coalesce(m.role, '')) in ('admin', 'head', 'owner', 'parent') as caregiver
      from public.family_members m
     where m.family_id = s.family_id
       and exists (select 1 from public.zad_family_council_votes v where v.session_id = s.id and v.voter_id = m.user_id)
  ), weights as (
    select uid, minor,
      case when minor and v_protected then 0.5
           when minor then 1
           when caregiver and v_protected then 2
           when caregiver then 1.5
           else 1 end
      + case when v_protected then 0 else least(0.5, 0.25 * (
          select count(*) from public.zad_family_council_sessions p
           where p.family_id = s.family_id and p.status = 'resolved' and p.resolved_at > now() - interval '90 days'
             and not public.zad_council_is_protected_domain(p.domain)
             and p.verdict -> 'unhappy' ? uid::text)) end as w
      from voters
  ), scored as (
    select o.option, o.n,
      coalesce(sum(w.w * v.score), 0) as total,
      -- اللي ماقالش رأيه في الاختيار ده صفر.
      case when count(v.voter_id) < (select count(*) from voters) then least(coalesce(min(v.score), 0), 0)
           else min(v.score) end as floor,
      coalesce(bool_or(v.veto and not (v_protected and w.minor)), false) as vetoed
    from jsonb_array_elements_text(s.options) with ordinality o(option, n)
    left join (public.zad_family_council_votes v join weights w on w.uid = v.voter_id)
      on v.session_id = s.id and v.option = o.option
    group by o.option, o.n
  ), alive as (
    -- مجموع قريب من الأحسن (٠٫١): اللي بيزعّل أقل بيكسب.
    select *, total >= max(total) over () - 0.1 as close from scored where not vetoed
  ), ranked as (
    select option, n, round(total, 3) as total,
           rank() over (order by floor desc, total desc) as r
      from alive where close and total > 0
  )
  select (array_agg(option order by n))[1] as option, (array_agg(total order by n))[1] as total, count(*) as ties
    into v_best from ranked where r = 1;
  v_ties := coalesce(v_best.ties, 0);
  if v_ties = 0 then return jsonb_build_object('ok', false, 'reason', 'no_agreement'); end if;
  if v_ties > 1 then return jsonb_build_object('ok', false, 'reason', 'tie'); end if;

  select coalesce(jsonb_agg(v.voter_id order by v.voter_id), '[]'::jsonb) into v_unhappy
    from public.zad_family_council_votes v
    join public.family_members m on m.family_id = s.family_id and m.user_id = v.voter_id
   where v.session_id = s.id and v.option = v_best.option and v.score < 0;

  v_verdict := jsonb_build_object('option', v_best.option, 'total', v_best.total, 'unhappy', v_unhappy, 'voters', v_have);
  update public.zad_family_council_sessions
     set status = 'resolved', verdict = v_verdict, resolved_at = now() where id = s.id;

  insert into public.app_notifications (user_id, title, message)
  select m.user_id, 'مجلس العيلة قرر', s.topic || ': ' || v_best.option
    from public.family_members m where m.family_id = s.family_id and m.user_id is not null;

  return jsonb_build_object('ok', true, 'option', v_best.option, 'voters', v_have);
end $$;

create or replace function public.zad_council_resolve_as(p_uid uuid, p_session uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare s public.zad_family_council_sessions;
begin
  select * into s from public.zad_family_council_sessions where id = p_session;
  if s.id is null or not exists (
    select 1 from public.family_members where family_id = s.family_id and user_id = p_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if s.status = 'open' and not public.zad_council_can_resolve(p_uid, s.id) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  return public.zad_council_settle(s.id) || jsonb_build_object('session_id', s.id, 'topic', s.topic);
end $$;

-- يحسم: اللي فتح الجلسة أو ولي أمر، والقاصر مايحسمش فلوس ولا صحة.
create or replace function public.zad_council_can_resolve(p_uid uuid, p_session uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.zad_family_council_sessions s
      join public.family_members m on m.family_id = s.family_id and m.user_id = p_uid
     where s.id = p_session
       and (s.created_by = p_uid or lower(coalesce(m.role, '')) in ('admin', 'head', 'owner', 'parent'))
       and not (public.zad_council_is_protected_domain(s.domain) and public.zad_council_is_minor(s.family_id, p_uid)));
$$;

create or replace function public.zad_council_outcome_as(p_uid uuid, p_session uuid, p_worked boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_worked is null then return jsonb_build_object('ok', false, 'reason', 'bad_outcome'); end if;
  update public.zad_family_council_sessions s
     set outcome = case when p_worked then 'worked' else 'not_worked' end, outcome_at = now()
   where s.id = p_session and s.status = 'resolved'
     and exists (select 1 from public.family_members m where m.family_id = s.family_id and m.user_id = p_uid)
     and not public.zad_council_is_minor(s.family_id, p_uid);
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_allowed'); end if;
  return jsonb_build_object('ok', true, 'session_id', p_session);
end $$;

-- قراية الشاشة والعقل: رأيي أنا بس، وعدد اللي صوّتوا. مفيش «مين اعترض» لحد غير صاحبه.
create or replace function public.zad_council_state_as(p_uid uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_family uuid := public.zad_council_home(p_uid);
begin
  return jsonb_build_object(
    'enabled', coalesce((select enabled from public.zad_server_flags where key = 'family_council'), false),
    'in_family', v_family is not null,
    'can_open_protected', v_family is not null and not public.zad_council_is_minor(v_family, p_uid),
    'sessions', coalesce((
      select jsonb_agg(x.j order by x.open desc, x.at desc) from (
        select s.status = 'open' as open, coalesce(s.resolved_at, s.created_at) as at, jsonb_build_object(
          'id', s.id, 'topic', s.topic, 'domain', s.domain, 'options', s.options, 'status', s.status,
          'closes_at', s.closes_at, 'created_at', s.created_at, 'resolved_at', s.resolved_at,
          'mine', s.created_by = p_uid,
          'can_resolve', s.status = 'open' and public.zad_council_can_resolve(p_uid, s.id),
          'can_veto', not (public.zad_council_is_protected_domain(s.domain) and public.zad_council_is_minor(s.family_id, p_uid)),
          'my_votes', coalesce((select jsonb_object_agg(v.option, jsonb_build_object('score', v.score, 'veto', v.veto))
                                  from public.zad_family_council_votes v where v.session_id = s.id and v.voter_id = p_uid), '{}'::jsonb),
          'voted', (select count(distinct v.voter_id) from public.zad_family_council_votes v
                      join public.family_members m on m.family_id = s.family_id and m.user_id = v.voter_id
                     where v.session_id = s.id),
          'members', (select count(distinct m.user_id) from public.family_members m where m.family_id = s.family_id and m.user_id is not null),
          'decision', s.verdict ->> 'option',
          'i_gave_way', coalesce(s.verdict -> 'unhappy' ? p_uid::text, false),
          'can_rate', s.status = 'resolved' and s.outcome is null and s.resolved_at < now() - interval '7 days'
                      and not public.zad_council_is_minor(s.family_id, p_uid),
          'outcome', s.outcome) as j
        from public.zad_family_council_sessions s
        where s.family_id = v_family and (s.status = 'open' or s.created_at > now() - interval '60 days')
        order by s.status = 'open' desc, coalesce(s.resolved_at, s.created_at) desc limit 20) x), '[]'::jsonb));
end $$;

-- كل ساعة: اللي ميعاده خلص يتحسم أو يتقفل من غير قرار، واللي اتحسم من أسبوع نسأل عليه مرة واحدة.
create or replace function public.zad_council_tick()
returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; v_res jsonb; v_n integer := 0;
begin
  for r in select id, created_by, topic from public.zad_family_council_sessions
            where status = 'open' and closes_at <= now() order by closes_at limit 200 for update skip locked loop
    v_res := public.zad_council_settle(r.id);
    if not (v_res ->> 'ok')::boolean then
      update public.zad_family_council_sessions set status = 'cancelled', resolved_at = now() where id = r.id;
      insert into public.app_notifications (user_id, title, message)
      values (r.created_by, 'مجلس العيلة اتقفل من غير قرار', r.topic);
    end if;
    v_n := v_n + 1;
  end loop;
  for r in update public.zad_family_council_sessions set follow_up_sent_at = now()
            where status = 'resolved' and outcome is null and follow_up_sent_at is null
              and resolved_at < now() - interval '7 days' and resolved_at > now() - interval '30 days'
        returning created_by, family_id, topic, verdict ->> 'option' as option loop
    if not public.zad_council_is_minor(r.family_id, r.created_by) then
      insert into public.app_notifications (user_id, title, message)
      values (r.created_by, 'القرار ده نفع؟', r.topic || ': ' || r.option);
    end if;
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;

-- أغلفة الموبايل: المستخدم من الـJWT بس.
create or replace function public.zad_council_open(p_topic text, p_domain text, p_options jsonb, p_hours integer default 48)
returns jsonb language sql security definer set search_path = public, pg_temp as $$
  select public.zad_council_open_as(auth.uid(), p_topic, p_domain, p_options, p_hours) $$;
create or replace function public.zad_council_vote(p_session uuid, p_option text, p_score numeric, p_veto boolean default false)
returns jsonb language sql security definer set search_path = public, pg_temp as $$
  select public.zad_council_vote_as(auth.uid(), p_session, p_option, p_score, p_veto) $$;
create or replace function public.zad_council_resolve(p_session uuid)
returns jsonb language sql security definer set search_path = public, pg_temp as $$
  select public.zad_council_resolve_as(auth.uid(), p_session) $$;
create or replace function public.zad_council_outcome(p_session uuid, p_worked boolean)
returns jsonb language sql security definer set search_path = public, pg_temp as $$
  select public.zad_council_outcome_as(auth.uid(), p_session, p_worked) $$;
create or replace function public.zad_council_state()
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_council_state_as(auth.uid()) $$;

revoke all on function
  public.zad_council_home(uuid), public.zad_council_settle(uuid), public.zad_council_can_resolve(uuid, uuid),
  public.zad_council_tick(), public.zad_council_is_minor(uuid, uuid),
  public.zad_council_open_as(uuid, text, text, jsonb, integer),
  public.zad_council_vote_as(uuid, uuid, text, numeric, boolean),
  public.zad_council_resolve_as(uuid, uuid), public.zad_council_outcome_as(uuid, uuid, boolean),
  public.zad_council_state_as(uuid)
  from public, anon, authenticated;
grant execute on function
  public.zad_council_open_as(uuid, text, text, jsonb, integer),
  public.zad_council_vote_as(uuid, uuid, text, numeric, boolean),
  public.zad_council_resolve_as(uuid, uuid), public.zad_council_outcome_as(uuid, uuid, boolean),
  public.zad_council_state_as(uuid)
  to service_role;
revoke all on function
  public.zad_council_open(text, text, jsonb, integer), public.zad_council_vote(uuid, text, numeric, boolean),
  public.zad_council_resolve(uuid), public.zad_council_outcome(uuid, boolean), public.zad_council_state()
  from public, anon;
grant execute on function
  public.zad_council_open(text, text, jsonb, integer), public.zad_council_vote(uuid, text, numeric, boolean),
  public.zad_council_resolve(uuid), public.zad_council_outcome(uuid, boolean), public.zad_council_state()
  to authenticated;

do $cron$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'zad-council-tick';
    perform cron.schedule('zad-council-tick', '37 * * * *', 'select public.zad_council_tick()');
  end if;
end $cron$;
