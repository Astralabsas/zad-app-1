-- E33 7.1 (قرار المالك): سمات كل فرد. اللي قاله/أكده صاحب الحساب + استنتاج من داتا الفرد نفسه، والخصوصية هنا في SQL.
--
-- الفرد = family_members.id (الناس اللي التطبيق بيعرضهم). p_member = null يعني «أنا» (حتى من غير عيلة).
-- «صاحب الحساب» = أدمن العيلة البالغ؛ ولأي حد: نفسه.
--
-- القواعد:
--   * القاصر: صفر استنتاج. بيظهر اللي اتكتب عنه بس.
--   * فرد من غير حساب: اللي صاحب الحساب كتبه بس.
--   * البالغ: بيشوف سماته المستنتجة ويقدر يوقفها. غيره (الأدمن) مايتحسبلوش ولا يشوف استنتاج إلا بعد موافقته.
--   * مفيش استنتاج من صحة ولا مكان: فئات مسموحة بالاسم، وفلتر كلمات صحية، وplace_label والمواقع مابتتقريش خالص.
--   * مفيش استنتاج متخزن: بيتحسب وقت القراية. المتخزن: اللي اتكتب باليد، ورأي «صح/غلط» (بمفتاح md5)، والموافقة.
--   * المخزن وفواتير البيت مش مصدر: مفيش ربط حقيقي بفرد (member_id بيتملى «أنا» تلقائياً).
--
-- التلات جداول مقفولة على العميل: القراية والكتابة من الدوال تحت بس. كلها cascade مع مسح الحساب.

create table if not exists public.zad_member_trait_facts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade, -- اللي كتبها
  subject_user_id uuid references auth.users(id) on delete cascade, -- عن مين (null: فرد من غير حساب)
  subject_member_id uuid references public.family_members(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 200),
  created_at timestamptz not null default now(),
  check (subject_user_id is not null or subject_member_id is not null)
);
create index if not exists zad_member_trait_facts_user_idx on public.zad_member_trait_facts (user_id);
create index if not exists zad_member_trait_facts_subject_idx on public.zad_member_trait_facts (subject_user_id);
create index if not exists zad_member_trait_facts_member_idx on public.zad_member_trait_facts (subject_member_id);

create table if not exists public.zad_member_trait_verdicts (
  user_id uuid not null references auth.users(id) on delete cascade, -- صاحب الرأي
  subject_user_id uuid not null references auth.users(id) on delete cascade,
  trait_key text not null check (char_length(trait_key) between 1 and 80),
  verdict text not null check (verdict in ('right', 'wrong')),
  decided_at timestamptz not null default now(),
  primary key (user_id, subject_user_id, trait_key)
);
create index if not exists zad_member_trait_verdicts_subject_idx on public.zad_member_trait_verdicts (subject_user_id);

create table if not exists public.zad_member_trait_consent (
  user_id uuid primary key references auth.users(id) on delete cascade, -- الفرد نفسه
  status text not null check (status in ('approved', 'stopped')),
  -- الموافقة لعضويته دي بالذات: خرج من العيلة ورجع = عضوية جديدة = موافقة جديدة.
  approved_member_id uuid references public.family_members(id) on delete set null,
  decided_at timestamptz not null default now()
);

alter table public.zad_member_trait_facts enable row level security;
alter table public.zad_member_trait_verdicts enable row level security;
alter table public.zad_member_trait_consent enable row level security;
revoke all on public.zad_member_trait_facts, public.zad_member_trait_verdicts, public.zad_member_trait_consent
  from anon, authenticated;
grant select on public.zad_member_trait_facts, public.zad_member_trait_verdicts, public.zad_member_trait_consent
  to service_role;

-- ── مساعدين داخليين (محدش بيناديهم من برّه) ─────────────────────────────────

-- قاصر بأي علامة: دور طفل، أو نوع طفل، أو سنة ميلاد ١٨ سنة أو أقل (من غير يوم الميلاد، فالشك لصالح الحماية).
create or replace function public.zad_trait_minor(p_who uuid, p_member uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(public.zad_is_minor_user(p_who), false)
    or exists (select 1 from public.family_members f
                where (f.id = p_member or f.user_id = p_who)
                  and (f.role = 'child' or f.member_kind = 'child'
                       or f.birth_year >= extract(year from now())::int - 18))
    or exists (select 1 from public.zad_household_members h
                where (h.linked_user_id = p_who or (h.user_id = p_who and h.kind = 'self'))
                  and h.archived_at is null
                  and (h.kind = 'child' or h.birth_year >= extract(year from now())::int - 18));
$$;
revoke all on function public.zad_trait_minor(uuid, uuid) from public, anon, authenticated, service_role;

create or replace function public.zad_trait_health_text(p_text text)
returns boolean language sql immutable set search_path = public as $$
  select coalesce(p_text, '') ~*
    '(صيدل|دوا|أدوي|ادوي|علاج|صح[ةهي]|طب[يى]|طبيب|دكتور|عياد|مستشف|معمل|مختبر|تحاليل|تحليل|أشع|اشع|سنان|بصريات|نظار|حمل|ولاد[ةه]|نفسي|عزبي|نهدي|pharm|clinic|hospital|medic|health|doctor|dr\.|\mlab\M|dent|optic|therap|nahdi|eczane|hastane|doktor|sağlık|saglik|klinik)';
$$;
revoke all on function public.zad_trait_health_text(text) from public, anon, authenticated, service_role;

-- مين المنادي بالنسبة للفرد. null = مالوش دعوة.
create or replace function public.zad_trait_scope(p_member uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_row public.family_members%rowtype;
  v_member uuid := p_member;
  v_subject uuid;
  v_is_me boolean;
  v_admin boolean := false;
begin
  if v_me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_member is null then
    v_subject := v_me;
    select id into v_member from public.family_members where user_id = v_me order by created_at, id limit 1;
    v_is_me := true;
  else
    select * into v_row from public.family_members where id = p_member;
    if not found then return null; end if;
    v_subject := v_row.user_id;
    v_is_me := coalesce(v_subject = v_me, false);
    if not v_is_me then
      v_admin := not public.zad_trait_minor(v_me, null) and exists (
        select 1 from public.family_members a
         where a.family_id = v_row.family_id and a.user_id = v_me and a.role = 'admin');
      if not v_admin then return null; end if;
    end if;
  end if;
  return jsonb_build_object('subject', v_subject, 'member', v_member, 'is_me', v_is_me,
    'minor', public.zad_trait_minor(v_subject, v_member));
end;
$$;
revoke all on function public.zad_trait_scope(uuid) from public, anon, authenticated, service_role;

-- هل الاستنتاج مسموح للمنادي ده دلوقتي؟ self | shared | minor | no_account | stopped | not_approved
create or replace function public.zad_trait_inference_state(p_scope jsonb)
returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_subject uuid := (p_scope ->> 'subject')::uuid;
  v_consent public.zad_member_trait_consent%rowtype;
begin
  if (p_scope ->> 'minor')::boolean then return 'minor'; end if;
  if v_subject is null then return 'no_account'; end if;
  select * into v_consent from public.zad_member_trait_consent where user_id = v_subject;
  if (p_scope ->> 'is_me')::boolean then
    return case when v_consent.status = 'stopped' then 'stopped' else 'self' end;
  end if;
  if v_consent.status = 'approved' and v_consent.approved_member_id = (p_scope ->> 'member')::uuid then
    return 'shared';
  end if;
  return 'not_approved';
end;
$$;
revoke all on function public.zad_trait_inference_state(jsonb) from public, anon, authenticated, service_role;

-- الاستنتاج من داتا الفرد نفسه (صفوف حسابه، أو ميعاد متعلّم عليه بعضويته). مابيتناداش غير بعد فحص الإذن.
create or replace function public.zad_member_trait_inferred(p_user uuid, p_member uuid)
returns table (trait_key text, kind text, source text, data jsonb, evidence integer, window_days integer, seen date)
language sql stable security definer set search_path = public, pg_temp as $$
  with tx as (
    select t.category, nullif(btrim(t.merchant_name), '') as merchant, t.created_at
      from public.zad_transactions t
     where t.user_id = p_user and t.is_expense and coalesce(t.txn_kind, 'expense') = 'expense'
       and nullif(btrim(t.for_person), '') is null -- صرف على حد تاني مش سمة صاحب الحساب
       and t.created_at >= now() - interval '90 days' and t.created_at <= now()
       and t.category in ('البقالة', 'المطاعم', 'المواصلات', 'الوقود', 'التعليم', 'الترفيه', 'الملابس', 'الاشتراكات')
       and not public.zad_trait_health_text(concat_ws(' ', t.merchant_name, t.title))
  ), spend as (
    select category, count(*)::int as n, max(created_at)::date as seen,
           round(100.0 * count(*) / sum(count(*)) over ())::int as share
      from tx group by category
  ), place as (
    select lower(merchant) as id, max(merchant) as name, count(distinct created_at::date)::int as n,
           max(created_at)::date as seen
      from tx
     where merchant is not null and category in ('المطاعم', 'الترفيه', 'الملابس', 'التعليم')
     group by lower(merchant)
  )
  (select 'spend:' || md5(category), 'spending', 'transactions',
          jsonb_build_object('category', category, 'share_pct', share), n, 90, seen
     from spend where n >= 5 and share >= 30 order by n desc, category limit 2)
  union all
  (select 'place:' || md5(id), 'interest', 'transactions', jsonb_build_object('name', left(name, 60)), n, 90, seen
     from place where n >= 3 order by n desc, id limit 3)
  union all
  (select 'oblig:' || md5(o.id::text), 'commitment', 'obligations',
          jsonb_build_object('title', left(o.title, 80), 'recurrence', o.recurrence), 1, 0, o.created_at::date
     from public.zad_obligations o
    where o.user_id = p_user and o.active and o.confirmed and o.recurrence <> 'once'
      and o.kind in ('rent', 'installment', 'tuition', 'utility') -- debt وother برّه
      and not public.zad_trait_health_text(concat_ws(' ', o.title, o.provider))
    order by o.created_at desc limit 5)
  union all
  (select 'sub:' || md5(s.id::text), 'commitment', 'subscriptions',
          jsonb_build_object('title', left(s.title, 80)), 1, 0, s.created_at::date
     from public.zad_subscriptions s
    where s.user_id = p_user and s.is_active
      and not public.zad_trait_health_text(concat_ws(' ', s.title, s.provider, s.category))
    order by s.created_at desc limit 5)
  union all
  (select 'appt:' || md5(a.id::text), 'appointment', 'appointments',
          jsonb_build_object('title', left(a.title, 80), 'recurrence', a.recurrence), 1, 0, a.updated_at::date
     from public.zad_appointments a
    where a.status = 'upcoming' and a.recurrence <> 'once' and a.kind in ('work', 'errand', 'family', 'personal')
      and not public.zad_trait_health_text(concat_ws(' ', a.title, a.notes))
      and (a.family_member_id = p_member
           or (a.user_id = p_user and nullif(btrim(a.for_person), '') is null
               and (a.family_member_id is null
                    or a.family_member_id in (select f.id from public.family_members f where f.user_id = p_user))))
    order by a.updated_at desc limit 5);
$$;
revoke all on function public.zad_member_trait_inferred(uuid, uuid) from public, anon, authenticated, service_role;

-- ── القراية ─────────────────────────────────────────────────────────────────

create or replace function public.zad_member_traits(p_member uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_scope jsonb := public.zad_trait_scope(p_member);
  v_subject uuid;
  v_member uuid;
  v_is_me boolean;
  v_minor boolean;
  v_state text;
  v_consent text;
  v_approved boolean;
  v_facts jsonb;
  v_traits jsonb := '[]'::jsonb;
  v_muted jsonb := '[]'::jsonb;
begin
  if v_scope is null then return jsonb_build_object('ok', false, 'reason', 'not_allowed'); end if;
  v_subject := (v_scope ->> 'subject')::uuid;
  v_member := (v_scope ->> 'member')::uuid;
  v_is_me := (v_scope ->> 'is_me')::boolean;
  v_minor := (v_scope ->> 'minor')::boolean;
  v_state := public.zad_trait_inference_state(v_scope);
  select status, coalesce(status = 'approved' and approved_member_id = v_member, false)
    into v_consent, v_approved
    from public.zad_member_trait_consent where user_id = v_subject;
  v_approved := coalesce(v_approved, false);
  if v_consent = 'approved' and not v_approved then v_consent := null; end if;

  select coalesce(jsonb_agg(f.row order by f.at desc), '[]'::jsonb) into v_facts from (
    select x.created_at as at, jsonb_build_object(
             'id', x.id, 'text', x.body, 'date', x.created_at::date,
             'source', case when x.user_id = v_me then 'you'
                            when x.user_id = x.subject_user_id then 'member' else 'holder' end,
             'can_delete', x.user_id = v_me or (v_is_me and not v_minor)) as row
      from public.zad_member_trait_facts x
     where case when v_is_me then x.subject_user_id = v_me
                -- الأدمن: اللي اتكتب على العضوية دي من صاحب الحساب. كلام الفرد عن نفسه بموافقته بس.
                else x.subject_member_id = v_member
                     and (x.user_id is distinct from x.subject_user_id or (v_approved and not v_minor)) end
    union all
    -- اللي قاله العميل في الشات وأكده («آه»): بتاعه هو بس.
    select m.updated_at, jsonb_build_object('id', m.id, 'text', m.value, 'date', m.updated_at::date,
             'source', 'said', 'can_delete', false)
      from public.zad_member_facts m
      join public.zad_household_members h on h.id = m.member_id and h.user_id = m.user_id and h.kind = 'self'
     where v_is_me and not v_minor and m.user_id = v_me and m.source = 'said'
       and m.expires_at is null and m.denied_at is null
  ) f;

  if v_state in ('self', 'shared') then
    with inferred as (
      select i.* from public.zad_member_trait_inferred(v_subject, v_member) i
    ), judged as (
      select i.*,
             -- «غلط» من المنادي أو من الفرد نفسه بتخبيها ٣٠ يوم.
             (select max(w.decided_at) + interval '30 days' from public.zad_member_trait_verdicts w
               where w.subject_user_id = v_subject and w.trait_key = i.trait_key and w.verdict = 'wrong'
                 and w.user_id = v_subject and w.decided_at > now() - interval '30 days') as subject_until,
             mine.verdict as my_verdict,
             case when mine.verdict = 'wrong' and mine.decided_at > now() - interval '30 days'
                  then mine.decided_at + interval '30 days' end as my_until
        from inferred i
        left join public.zad_member_trait_verdicts mine
          on mine.user_id = v_me and mine.subject_user_id = v_subject and mine.trait_key = i.trait_key
    )
    select coalesce(jsonb_agg(jsonb_build_object(
               'key', trait_key, 'kind', kind, 'source', source, 'data', data, 'evidence', evidence,
               'window_days', window_days, 'date', seen, 'confirmed', coalesce(my_verdict = 'right', false))
             order by kind, seen desc, trait_key) filter (where my_until is null and subject_until is null), '[]'::jsonb),
           coalesce(jsonb_agg(jsonb_build_object('key', trait_key, 'kind', kind, 'data', data, 'until', my_until)
             order by my_until, trait_key) filter (where my_until is not null), '[]'::jsonb)
      into v_traits, v_muted
      from judged;
  end if;

  return jsonb_build_object('ok', true, 'is_me', v_is_me, 'minor', v_minor, 'inference', v_state,
    'consent', v_consent,
    'can_share', v_is_me and not v_minor and v_member is not null,
    'can_add', not (v_is_me and v_minor),
    'facts', v_facts, 'traits', v_traits, 'muted', v_muted);
end;
$$;
revoke all on function public.zad_member_traits(uuid) from public, anon;
grant execute on function public.zad_member_traits(uuid) to authenticated;

-- ── الكتابة ─────────────────────────────────────────────────────────────────

create or replace function public.zad_member_trait_add(p_member uuid, p_text text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_scope jsonb := public.zad_trait_scope(p_member);
  v_text text := btrim(coalesce(p_text, ''));
  v_subject uuid;
  v_member uuid;
  v_id uuid;
begin
  if v_scope is null or ((v_scope ->> 'is_me')::boolean and (v_scope ->> 'minor')::boolean) then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  if char_length(v_text) not between 1 and 200 then
    return jsonb_build_object('ok', false, 'reason', 'bad_text');
  end if;
  v_subject := (v_scope ->> 'subject')::uuid;
  v_member := (v_scope ->> 'member')::uuid;
  if (select count(*) from public.zad_member_trait_facts
       where user_id = auth.uid() and subject_user_id is not distinct from v_subject
         and (v_subject is not null or subject_member_id = v_member)) >= 50 then
    return jsonb_build_object('ok', false, 'reason', 'too_many');
  end if;
  insert into public.zad_member_trait_facts (user_id, subject_user_id, subject_member_id, body)
  values (auth.uid(), v_subject, v_member, v_text) returning id into v_id;
  return jsonb_build_object('ok', true, 'id', v_id);
end;
$$;
revoke all on function public.zad_member_trait_add(uuid, text) from public, anon;
grant execute on function public.zad_member_trait_add(uuid, text) to authenticated;

-- اللي كتبها، أو الفرد البالغ اللي مكتوبة عنه.
create or replace function public.zad_member_trait_delete(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  delete from public.zad_member_trait_facts
   where id = p_id
     and (user_id = v_me or (subject_user_id = v_me and not public.zad_trait_minor(v_me, null)));
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.zad_member_trait_delete(uuid) from public, anon;
grant execute on function public.zad_member_trait_delete(uuid) to authenticated;

-- صح / غلط (غلط = تخبية ٣٠ يوم) / clear (رجّعها). على سمة المنادي شايفها بس.
create or replace function public.zad_member_trait_verdict(p_member uuid, p_key text, p_verdict text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_scope jsonb := public.zad_trait_scope(p_member);
  v_subject uuid;
begin
  if v_scope is null or public.zad_trait_inference_state(v_scope) not in ('self', 'shared') then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  if p_verdict is null or p_verdict not in ('right', 'wrong', 'clear') then
    return jsonb_build_object('ok', false, 'reason', 'bad_verdict');
  end if;
  v_subject := (v_scope ->> 'subject')::uuid;
  if p_verdict = 'clear' then
    delete from public.zad_member_trait_verdicts
     where user_id = auth.uid() and subject_user_id = v_subject and trait_key = p_key;
    return jsonb_build_object('ok', true);
  end if;
  if not exists (select 1 from public.zad_member_trait_inferred(v_subject, (v_scope ->> 'member')::uuid) i
                  where i.trait_key = p_key) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  insert into public.zad_member_trait_verdicts (user_id, subject_user_id, trait_key, verdict)
  values (auth.uid(), v_subject, p_key, p_verdict)
  on conflict (user_id, subject_user_id, trait_key) do update set verdict = excluded.verdict, decided_at = now();
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.zad_member_trait_verdict(uuid, text, text) from public, anon;
grant execute on function public.zad_member_trait_verdict(uuid, text, text) to authenticated;

-- الموافقة أو الإيقاف: عن نفسي بس. clear = رجوع للخاص (بيتحسبلي أنا بس). القاصر مالوش (مفيش استنتاج أصلاً).
create or replace function public.zad_member_trait_consent_set(p_status text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_scope jsonb := public.zad_trait_scope(null);
  v_member uuid;
begin
  if (v_scope ->> 'minor')::boolean then
    return jsonb_build_object('ok', false, 'reason', 'minor_no_inference');
  end if;
  if p_status is null or p_status not in ('approved', 'stopped', 'clear') then
    return jsonb_build_object('ok', false, 'reason', 'bad_status');
  end if;
  if p_status = 'clear' then
    delete from public.zad_member_trait_consent where user_id = auth.uid();
    return jsonb_build_object('ok', true);
  end if;
  v_member := (v_scope ->> 'member')::uuid;
  if p_status = 'approved' and v_member is null then
    return jsonb_build_object('ok', false, 'reason', 'no_family');
  end if;
  insert into public.zad_member_trait_consent (user_id, status, approved_member_id)
  values (auth.uid(), p_status, case when p_status = 'approved' then v_member end)
  on conflict (user_id) do update
    set status = excluded.status, approved_member_id = excluded.approved_member_id, decided_at = now();
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.zad_member_trait_consent_set(text) from public, anon;
grant execute on function public.zad_member_trait_consent_set(text) to authenticated;

-- ── تصدير بياناتي ───────────────────────────────────────────────────────────
-- نسخة 20261115140000 + مفتاح member_traits_about_me: اللي غيري كتبه أو حكم فيه عني (الأعمدة user_id بتغطي اللي أنا كتبته).

create or replace function public.zad_export_my_data()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public'
set statement_timeout to '20s'
as $function$
declare
  v_user uuid := auth.uid();
  v_out jsonb := '{}'::jsonb;
  v_rows jsonb;
  v_count int;
  v_cap constant int := 2000;
  v_skip_tables constant text[] := array[
    'dashboard_admins', 'zad_rate_gate', 'zad_turn_gate', 'zad_brain_queue', 'zad_health_daily',
    'zad_device_send_keys', 'zad_fcm_tokens', 'family_typing_status'
  ];
  v_secret_cols constant text[] := array[
    'token', 'purchase_token', 'key_hash', 'fcm_tokens', 'idempotency_key', 'dedupe_hash', 'fuzzy_tokens', 'admin_chat'
  ];
  t record;
begin
  if v_user is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;

  select to_jsonb(u) - v_secret_cols into v_rows from public.zad_users u where u.id = v_user;
  v_out := v_out || jsonb_build_object('zad_users', case when v_rows is null then '[]'::jsonb else jsonb_build_array(v_rows) end);

  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables tb
        on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
     where c.table_schema = 'public' and c.column_name = 'user_id' and c.data_type = 'uuid'
       and c.table_name <> all (v_skip_tables)
     order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(x) - $2), ''[]''::jsonb), count(*)::int
         from (select * from public.%I where user_id = $1 limit %s) x',
      t.table_name, v_cap + 1)
      into v_rows, v_count
      using v_user, v_secret_cols;
    if v_count > 0 then
      if v_count > v_cap then
        v_rows := v_rows - v_cap;  -- الصف الزيادة كان بس عشان نعرف إنه اتقص
        v_out := v_out || jsonb_build_object('_truncated', coalesce(v_out -> '_truncated', '[]'::jsonb) || to_jsonb(t.table_name));
      end if;
      v_out := v_out || jsonb_build_object(t.table_name, v_rows);
    end if;
  end loop;

  select coalesce(jsonb_agg(r), '[]'::jsonb) into v_rows from (
    select jsonb_build_object('text', f.body, 'created_at', f.created_at) as r
      from public.zad_member_trait_facts f where f.subject_user_id = v_user and f.user_id <> v_user
    union all
    select jsonb_build_object('trait_key', w.trait_key, 'verdict', w.verdict, 'decided_at', w.decided_at)
      from public.zad_member_trait_verdicts w where w.subject_user_id = v_user and w.user_id <> v_user
    limit 2000
  ) q;
  if jsonb_array_length(v_rows) > 0 then
    v_out := v_out || jsonb_build_object('member_traits_about_me', v_rows);
  end if;

  return jsonb_build_object(
    'exported_at', now(),
    'user_id', v_user,
    'row_cap_per_table', v_cap,
    'data', v_out
  );
end;
$function$;

revoke all on function public.zad_export_my_data() from public, anon;
grant execute on function public.zad_export_my_data() to authenticated;
