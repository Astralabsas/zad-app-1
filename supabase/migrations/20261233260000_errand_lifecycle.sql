-- م١ الشريحة ١: رحلة «الطلب» من أولها لآخرها في قاعدة البيانات.
--
-- الحالات (zad_agent_handoffs.status لصفوف errand):
--   pending ⇒ delivered ⇒ accepted ⇒ done
--                       ⇘ declined (ويتحوّل لحد تاني لو ينفع، صف جديد pending)
--   accepted ⇒ awaiting_approval (فلوس البيت فوق حد المنفّذ) ⇒ done | approval_declined ⇒ done (من جيبه)
--   pending|delivered ⇒ expired (محدش رد، zad_errand_expire_service) ويتحوّل زي الرفض.
--   accepted ⇒ alt_proposed (المنتج مش موجود وفيه بديل) ⇒ alt_accepted (اللي طلب وافق) ⇒ done | unavailable
--   accepted ⇒ unavailable (مش موجود ومفيش بديل).
--
-- المبادئ (قرار المالك ٢١/١٢):
--   * الصلاحية على فلوس البيت «مسؤولية» صريحة في zad_family_responsibilities، مش دور ولا صلة قرابة.
--     بتتحدد بمجال وحد مبلغ ومدة، وبتتلغي. الأدمن الحالي بيتسجّل مسؤول كبداية بس (seed تحت)، وبعد كده
--     المسؤولية بتتنقل وتتشال من غير ما الدور يتغير.
--   * الدفع من جيب المنفّذ مالوش موافقة حد، والمبلغ مابيتكتبش على صف الطلب (المرسل بيشوف الصف)، بيتسجّل
--     في دفتر المنفّذ بس.
--   * الشرا نفسه (فلوس + مخزن) من باب الشرا الواحد private.zad_record_purchase_impl، و id الشرا = id الطلب:
--     طلب واحد = شرا واحد، والإعادة بعد انقطاع النت بترجع نفس النتيجة من غير كتابة تانية.
--   * كل انتقال حالة بيتسجّل في zad_errand_log (تريجر)، أياً كان مين كتب.
--   * القاصر (zad_handoff_is_minor) مايمسكش فلوس البيت ومايتحوّلّوش طلب.
--
-- الرجوع: drop function zad_errand_answer[_impl|_service], zad_errand_reroute, zad_errand_expire_service,
--   zad_errand_unavailable, zad_errand_alt_answer, zad_errand_done, zad_errand_record, zad_errand_approve,
--   zad_errand_inbox, zad_responsibility_set, zad_responsibility_consent, zad_holds_responsibility[_for];
--   drop table zad_errand_log, zad_family_responsibilities;
--   رجّع شرط الحالة من 20261233060000؛ والأعمدة الجديدة على zad_agent_handoffs تفضل (فاضية).

-- ── الحالات والأعمدة ────────────────────────────────────────────────────────

alter table public.zad_agent_handoffs drop constraint if exists zad_agent_handoffs_status_check;
alter table public.zad_agent_handoffs add constraint zad_agent_handoffs_status_check check (
  status in ('pending', 'delivered', 'accepted', 'declined', 'expired',
             'awaiting_approval', 'approval_declined', 'done', 'alt_proposed', 'alt_accepted', 'unavailable')
);
alter table public.zad_agent_handoffs add column if not exists paid_from text
  check (paid_from is null or paid_from in ('own', 'house'));
-- فلوس البيت بس: المبلغ والصنف اللي مستنيين موافقة. الدفع من الجيب مابيتكتبش هنا.
alter table public.zad_agent_handoffs add column if not exists house_amount numeric
  check (house_amount is null or (house_amount > 0 and house_amount <= 1000000));
alter table public.zad_agent_handoffs add column if not exists item_name text
  check (item_name is null or char_length(item_name) between 1 and 80);
alter table public.zad_agent_handoffs add column if not exists item_qty numeric
  check (item_qty is null or (item_qty > 0 and item_qty <= 1000));
alter table public.zad_agent_handoffs add column if not exists approved_by uuid references auth.users(id) on delete set null;
alter table public.zad_agent_handoffs add column if not exists done_at timestamptz;
-- أدوار منفصلة: المنفّذ to_user_id، وصاحب القرار approved_by، وصاحب الفلوس paid_by (دفتره اتسجّل عليه الشرا)،
-- والمستفيد for_user (فاضي = البيت كله).
alter table public.zad_agent_handoffs add column if not exists paid_by uuid references auth.users(id) on delete set null;
alter table public.zad_agent_handoffs add column if not exists for_user uuid references auth.users(id) on delete set null;
-- المنتج مش موجود: البديل اللي المنفّذ اقترحه ومستني موافقة اللي طلب.
alter table public.zad_agent_handoffs add column if not exists alt_item text
  check (alt_item is null or char_length(alt_item) between 1 and 80);

-- ── المسؤوليات ─────────────────────────────────────────────────────────────
--
-- مسؤولية = (مين، في أنهي مجال، عن مين، لحد إمتى، بحد فلوس قد إيه). مش دور ولا صلة قرابة.
--   * أكتر من مسؤول في نفس المجال عادي (أم وأب الاتنين ماسكين فلوس البيت، بحدود مختلفة).
--   * subject_user = الشخص اللي المسؤولية عنه (ابن ماسك رعاية أبوه). فاضي = البيت كله.
--   * المسؤولية عن بالغ ماتشتغلش غير بموافقته (consent_at). هو يقدر يلغيها في أي وقت.
--     الصفة القانونية (وصي) مش مدعومة هنا: محتاجة إثبات برا التطبيق.
--   * الطفل (Child Mode) نموذج حماية منفصل: مايمسكش مسؤولية، ومايبقاش subject هنا.
--   * المنفّذ (to_user) وصاحب القرار (approved_by) وصاحب الفلوس (paid_by) والمستفيد (for_user) أعمدة
--     منفصلة على الطلب نفسه.

create table if not exists public.zad_family_responsibilities (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.family_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  domain text not null check (domain in ('house_money', 'care', 'appointments', 'groceries', 'medicine')),
  subject_user uuid references auth.users(id) on delete cascade,
  max_amount numeric check (max_amount is null or max_amount > 0),
  ends_at timestamptz,
  granted_by uuid references auth.users(id) on delete set null,
  consent_at timestamptz,
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  check (subject_user is null or subject_user <> user_id)
);
create unique index if not exists zad_family_responsibilities_one_active
  on public.zad_family_responsibilities (family_id, user_id, domain,
     coalesce(subject_user, '00000000-0000-0000-0000-000000000000'::uuid)) where revoked_at is null;
alter table public.zad_family_responsibilities enable row level security;
revoke all on public.zad_family_responsibilities from public, anon, authenticated;
grant select on public.zad_family_responsibilities to authenticated;
-- مسؤوليات البيت كله: أفراد البيت يشوفوها (دي قاعدة البيت). المسؤولية عن شخص: هو والماسك واللي إدّاها بس.
drop policy if exists zad_family_responsibilities_select on public.zad_family_responsibilities;
create policy zad_family_responsibilities_select on public.zad_family_responsibilities
  for select to authenticated using (
    case when subject_user is null then exists (
      select 1 from public.family_members m where m.family_id = zad_family_responsibilities.family_id and m.user_id = auth.uid())
    else auth.uid() in (user_id, subject_user, granted_by) end);

create or replace function public.zad_holds_responsibility_for(p_family uuid, p_user uuid, p_domain text,
  p_amount numeric, p_subject uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.zad_family_responsibilities r
     where r.family_id = p_family and r.user_id = p_user and r.domain = p_domain and r.revoked_at is null
       and r.subject_user is not distinct from p_subject
       and (r.subject_user is null or r.consent_at is not null)
       and (r.ends_at is null or r.ends_at > now())
       and (p_amount is null or r.max_amount is null or r.max_amount >= p_amount))
  and not coalesce(public.zad_handoff_is_minor(p_family, p_user), false);
$$;
revoke all on function public.zad_holds_responsibility_for(uuid, uuid, text, numeric, uuid) from public, anon, authenticated;

create or replace function public.zad_holds_responsibility(p_family uuid, p_user uuid, p_domain text, p_amount numeric)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_holds_responsibility_for(p_family, p_user, p_domain, p_amount, null);
$$;
revoke all on function public.zad_holds_responsibility(uuid, uuid, text, numeric) from public, anon, authenticated;

-- تشغيل/إيقاف مسؤولية.
-- عن البيت كله: الماسك الحالي للمجال يضيف بالغ تاني (أو يغيّر حده)، أو الشخص ياخدها لنفسه لو محدش ماسكها.
-- عن شخص بالغ: أي حد في البيت يعرض، والصف مابيشتغلش غير لما الشخص يوافق (zad_responsibility_consent).
--   ولو الشخص نفسه هو اللي بيدّيها، بتشتغل على طول.
-- الإيقاف: الماسك، أو اللي إدّاها، أو الشخص اللي المسؤولية عنه.
create or replace function public.zad_responsibility_set(p_user uuid, p_domain text, p_on boolean,
  p_max numeric default null, p_until timestamptz default null, p_subject uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); v_family uuid; v_row public.zad_family_responsibilities%rowtype;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_domain is null or p_domain not in ('house_money', 'care', 'appointments', 'groceries', 'medicine')
     or p_on is null or p_user is null or p_subject = p_user
     or (p_max is not null and (p_max = 'NaN'::numeric or p_max <= 0 or p_max > 1000000))
     or (p_until is not null and p_until <= now()) then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select a.family_id into v_family from public.family_members a
    join public.family_members b on b.family_id = a.family_id and b.user_id = p_user
   where a.user_id = v_me
     and (p_subject is null or exists (select 1 from public.family_members c
                                        where c.family_id = a.family_id and c.user_id = p_subject))
   limit 1;
  if v_family is null then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  perform pg_advisory_xact_lock(hashtextextended('zad_resp:' || v_family::text || p_domain, 0));

  if p_on then
    if coalesce(public.zad_handoff_is_minor(v_family, p_user), false) then
      return jsonb_build_object('ok', false, 'reason', 'minor');
    end if;
    if p_subject is not null and coalesce(public.zad_handoff_is_minor(v_family, p_subject), false) then
      return jsonb_build_object('ok', false, 'reason', 'minor_subject');
    end if;
    if p_subject is null
       and not public.zad_holds_responsibility(v_family, v_me, p_domain, null)
       and not (v_me = p_user and not exists (select 1 from public.zad_family_responsibilities
                 where family_id = v_family and domain = p_domain and subject_user is null and revoked_at is null
                   and (ends_at is null or ends_at > now()))) then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    end if;
    update public.zad_family_responsibilities set revoked_at = now()
     where family_id = v_family and user_id = p_user and domain = p_domain
       and subject_user is not distinct from p_subject and revoked_at is null;
    insert into public.zad_family_responsibilities
      (family_id, user_id, domain, subject_user, max_amount, ends_at, granted_by, consent_at)
    values (v_family, p_user, p_domain, p_subject, p_max, p_until, v_me,
            case when p_subject is null or p_subject = v_me then now() end)
    returning * into v_row;
    return jsonb_build_object('ok', true, 'on', true, 'id', v_row.id,
                              'needs_consent', v_row.consent_at is null);
  end if;

  select * into v_row from public.zad_family_responsibilities
   where family_id = v_family and user_id = p_user and domain = p_domain
     and subject_user is not distinct from p_subject and revoked_at is null;
  if not found then return jsonb_build_object('ok', true, 'on', false, 'already', true); end if;
  if v_me <> p_user and v_row.granted_by is distinct from v_me and v_row.subject_user is distinct from v_me then
    return jsonb_build_object('ok', false, 'reason', 'not_allowed');
  end if;
  update public.zad_family_responsibilities set revoked_at = now() where id = v_row.id;
  return jsonb_build_object('ok', true, 'on', false);
end;
$$;
revoke all on function public.zad_responsibility_set(uuid, text, boolean, numeric, timestamptz, uuid) from public, anon;
grant execute on function public.zad_responsibility_set(uuid, text, boolean, numeric, timestamptz, uuid) to authenticated;

-- الشخص اللي المسؤولية عنه يوافق أو يرفض. محدش غيره.
create or replace function public.zad_responsibility_consent(p_id uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_row public.zad_family_responsibilities%rowtype;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_ok is null then return jsonb_build_object('ok', false, 'reason', 'invalid_input'); end if;
  select * into v_row from public.zad_family_responsibilities
   where id = p_id and subject_user = auth.uid() and revoked_at is null for update;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if v_row.consent_at is not null then return jsonb_build_object('ok', true, 'already', true); end if;
  if p_ok then update public.zad_family_responsibilities set consent_at = now() where id = p_id;
  else update public.zad_family_responsibilities set revoked_at = now() where id = p_id; end if;
  return jsonb_build_object('ok', true, 'on', p_ok);
end;
$$;
revoke all on function public.zad_responsibility_consent(uuid, boolean) from public, anon;
grant execute on function public.zad_responsibility_consent(uuid, boolean) to authenticated;

-- بداية بس: الأدمن الحالي في كل بيت مسؤول عن فلوس البيت من غير حد. بعد كده بتتغير من الدالة فوق.
insert into public.zad_family_responsibilities (family_id, user_id, domain, consent_at)
select distinct m.family_id, m.user_id, 'house_money', now() from public.family_members m
 where m.role = 'admin' and m.user_id is not null
   and not coalesce(public.zad_handoff_is_minor(m.family_id, m.user_id), false)
on conflict do nothing;

-- ── سجل الانتقالات ──────────────────────────────────────────────────────────

create table if not exists public.zad_errand_log (
  id bigserial primary key,
  handoff_id uuid not null references public.zad_agent_handoffs(id) on delete cascade,
  actor uuid,
  from_status text,
  to_status text not null,
  at timestamptz not null default now()
);
create index if not exists zad_errand_log_handoff on public.zad_errand_log (handoff_id, id);
alter table public.zad_errand_log enable row level security;
revoke all on public.zad_errand_log from public, anon, authenticated;
grant select on public.zad_errand_log to authenticated;
drop policy if exists zad_errand_log_select on public.zad_errand_log;
create policy zad_errand_log_select on public.zad_errand_log for select to authenticated using (exists (
  select 1 from public.zad_agent_handoffs h where h.id = zad_errand_log.handoff_id
     and auth.uid() in (h.from_user_id, h.to_user_id, h.approved_by)));

create or replace function public.zad_errand_log_trg()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.handoff_kind = 'errand' and (tg_op = 'INSERT' or new.status is distinct from old.status) then
    insert into public.zad_errand_log (handoff_id, actor, from_status, to_status)
    values (new.id, auth.uid(), case when tg_op = 'UPDATE' then old.status end, new.status);
  end if;
  return null;
end;
$$;
revoke all on function public.zad_errand_log_trg() from public, anon, authenticated;
drop trigger if exists trg_zad_errand_log on public.zad_agent_handoffs;
create trigger trg_zad_errand_log after insert or update of status on public.zad_agent_handoffs
  for each row execute function public.zad_errand_log_trg();

-- ── الرد: هعملها / مش هقدر ──────────────────────────────────────────────────

-- المستلم بس. الرد التاني على نفس الطلب بيرجع الحالة من غير تغيير. الرفض بيحوّل الطلب لبالغ تاني في البيت
-- (مش المرسل ولا حد رفضه قبل كده)، مرتين بالكتير، ومش في الفلوس ولا الصحة.
create or replace function public.zad_errand_answer_impl(p_me uuid, p_handoff uuid, p_accept boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if p_me is null or p_handoff is null or p_accept is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> p_me or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status not in ('pending', 'delivered') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if p_accept then
    update public.zad_agent_handoffs set status = 'accepted' where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'accepted');
  end if;

  update public.zad_agent_handoffs set status = 'declined' where id = h.id;
  return public.zad_errand_reroute(h, 'declined');
end;
$$;
revoke all on function public.zad_errand_answer_impl(uuid, uuid, boolean) from public, anon, authenticated;

-- صف جديد pending لبالغ تاني في البيت (مش المرسل ولا حد رفض أو سكت قبل كده)، مرتين بالكتير، ومش في الفلوس
-- ولا الصحة. شخص اختار مايستلمش طلبات بيتعدّى.
create or replace function public.zad_errand_reroute(h public.zad_agent_handoffs, p_status text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_chain jsonb; v_next uuid; v_next_alias text;
begin
  v_chain := coalesce(h.payload -> 'declined_by', '[]'::jsonb) || to_jsonb(h.to_user_id::text);
  if jsonb_array_length(v_chain) > 2 or public.zad_handoff_is_protected_domain(h.payload ->> 'domain') then
    return jsonb_build_object('ok', true, 'status', p_status);
  end if;
  select m.user_id, m.alias into v_next, v_next_alias from public.family_members m
   where m.family_id = h.family_id and m.user_id is not null and m.user_id <> h.from_user_id
     and not (v_chain ? m.user_id::text)
     and not coalesce(public.zad_handoff_is_minor(h.family_id, m.user_id), false)
   order by m.id limit 1;
  if v_next is null then return jsonb_build_object('ok', true, 'status', p_status); end if;
  insert into public.zad_agent_handoffs (family_id, from_user_id, to_user_id, subject_person_id, handoff_kind, payload, for_user)
  values (h.family_id, h.from_user_id, v_next, h.subject_person_id, 'errand',
          h.payload || jsonb_build_object('declined_by', v_chain, 'rerouted_from', h.id), h.for_user);
  return jsonb_build_object('ok', true, 'status', p_status, 'rerouted_to', coalesce(v_next_alias, ''));
end;
$$;
revoke all on function public.zad_errand_reroute(public.zad_agent_handoffs, text) from public, anon, authenticated;

-- الكرون (service_role): طلب محدش رد عليه في وقته بيتقفل expired ويتحوّل زي الرفض.
-- الوقت نفسه (امتى) قراره في errandExpiry.ts.
create or replace function public.zad_errand_expire_service(p_handoff uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff and handoff_kind = 'errand' for update;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if h.status not in ('pending', 'delivered') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  update public.zad_agent_handoffs set status = 'expired' where id = h.id;
  return public.zad_errand_reroute(h, 'expired');
end;
$$;
revoke all on function public.zad_errand_expire_service(uuid) from public, anon, authenticated;
grant execute on function public.zad_errand_expire_service(uuid) to service_role;

-- المنفّذ وصل ولقى المنتج مش موجود: يقترح بديل (يستنى موافقة اللي طلب) أو يقفل الطلب «مش موجود».
create or replace function public.zad_errand_unavailable(p_handoff uuid, p_alt text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype; v_alt text := left(nullif(btrim(coalesce(p_alt, '')), ''), 80);
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> auth.uid() or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status in ('alt_proposed', 'unavailable') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if h.status <> 'accepted' then return jsonb_build_object('ok', false, 'reason', 'not_accepted', 'status', h.status); end if;
  update public.zad_agent_handoffs
     set status = case when v_alt is null then 'unavailable' else 'alt_proposed' end, alt_item = v_alt
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', case when v_alt is null then 'unavailable' else 'alt_proposed' end);
end;
$$;
revoke all on function public.zad_errand_unavailable(uuid, text) from public, anon;
grant execute on function public.zad_errand_unavailable(uuid, text) to authenticated;

-- اللي طلب بس يوافق على البديل (alt_accepted بالصنف الجديد، والمنفّذ يكمّل «جبته») أو يرفضه (unavailable).
-- حالة منفصلة عن accepted لأن حارس 20261233060000 بيمنع المرسل يكتب accepted (القبول بتاع المنفّذ بس).
create or replace function public.zad_errand_alt_answer(p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.zad_agent_handoffs%rowtype;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_ok is null then return jsonb_build_object('ok', false, 'reason', 'invalid_input'); end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.from_user_id <> auth.uid() or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status <> 'alt_proposed' then return jsonb_build_object('ok', true, 'already', true, 'status', h.status); end if;
  update public.zad_agent_handoffs
     set status = case when p_ok then 'alt_accepted' else 'unavailable' end,
         item_name = case when p_ok then h.alt_item else h.item_name end
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', case when p_ok then 'alt_accepted' else 'unavailable' end);
end;
$$;
revoke all on function public.zad_errand_alt_answer(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_alt_answer(uuid, boolean) to authenticated;

create or replace function public.zad_errand_answer(p_handoff uuid, p_accept boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  return public.zad_errand_answer_impl(auth.uid(), p_handoff, p_accept);
end;
$$;
revoke all on function public.zad_errand_answer(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_answer(uuid, boolean) to authenticated;

-- بوت تيليجرام: نفس الرد باسم المستخدم اللي البوت اتأكد منه.
create or replace function public.zad_errand_answer_service(p_user uuid, p_handoff uuid, p_accept boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'forbidden' using errcode = '42501'; end if;
  return public.zad_errand_answer_impl(p_user, p_handoff, p_accept);
end;
$$;
revoke all on function public.zad_errand_answer_service(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.zad_errand_answer_service(uuid, uuid, boolean) to service_role;

-- ── التنفيذ: «جبته» ─────────────────────────────────────────────────────────

-- الشرا على دفتر p_payer. id الشرا = id الطلب، فالإعادة مابتكتبش تاني.
create or replace function public.zad_errand_record(h public.zad_agent_handoffs, p_payer uuid, p_amount numeric,
  p_item text, p_qty numeric)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  return private.zad_record_purchase_impl(p_payer, jsonb_build_object(
    'id', h.id, 'amount', p_amount, 'title', p_item, 'source_type', 'errand', 'wallet', 'cash',
    'lines', jsonb_build_array(jsonb_build_object('name', p_item, 'quantity', ceil(p_qty), 'to', 'pantry'))));
end;
$$;
revoke all on function public.zad_errand_record(public.zad_agent_handoffs, uuid, numeric, text, numeric) from public, anon, authenticated;

create or replace function public.zad_errand_done(p_handoff uuid, p_paid_from text, p_amount numeric,
  p_item text, p_qty numeric default 1)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); h public.zad_agent_handoffs%rowtype; v_item text; r jsonb;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  v_item := left(nullif(btrim(coalesce(p_item, '')), ''), 80);
  if p_paid_from not in ('own', 'house') or p_amount is null or p_amount = 'NaN'::numeric
     or p_amount <= 0 or p_amount > 1000000 or v_item is null
     or p_qty is null or p_qty = 'NaN'::numeric or p_qty <= 0 or p_qty > 1000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.to_user_id <> v_me or h.handoff_kind <> 'errand' then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status in ('done', 'awaiting_approval') then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if h.status not in ('accepted', 'alt_accepted', 'approval_declined')
     or (h.status = 'approval_declined' and p_paid_from = 'house') then
    return jsonb_build_object('ok', false, 'reason', 'not_accepted', 'status', h.status);
  end if;

  if p_paid_from = 'house' and not public.zad_holds_responsibility(h.family_id, v_me, 'house_money', p_amount) then
    if not exists (select 1 from public.zad_family_responsibilities x
                    where x.family_id = h.family_id and x.domain = 'house_money' and x.revoked_at is null
                      and (x.ends_at is null or x.ends_at > now())) then
      return jsonb_build_object('ok', false, 'reason', 'no_house_money_holder');
    end if;
    update public.zad_agent_handoffs
       set status = 'awaiting_approval', paid_from = 'house', house_amount = round(p_amount, 2),
           item_name = v_item, item_qty = p_qty
     where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'awaiting_approval');
  end if;

  r := public.zad_errand_record(h, v_me, p_amount, v_item, p_qty);
  if coalesce((r ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'reason', coalesce(r ->> 'reason', 'purchase_failed'));
  end if;
  update public.zad_agent_handoffs
     set status = 'done', paid_from = p_paid_from, done_at = now(), item_name = v_item, item_qty = p_qty,
         house_amount = case when p_paid_from = 'house' then round(p_amount, 2) end,
         approved_by = case when p_paid_from = 'house' then v_me end,
         paid_by = v_me, for_user = coalesce(h.for_user, h.from_user_id)
   where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'done', 'paid_from', p_paid_from);
end;
$$;
revoke all on function public.zad_errand_done(uuid, text, numeric, text, numeric) from public, anon;
grant execute on function public.zad_errand_done(uuid, text, numeric, text, numeric) to authenticated;

-- ── الموافقة على فلوس البيت ────────────────────────────────────────────────

-- المسؤول عن فلوس البيت (بحد يغطي المبلغ) بس. الموافقة بتسجّل الشرا على دفتره هو (هو ميزانية البيت)،
-- والمشتري متسجّل في الطلب. الرفض بيرجّع القرار للمشتري: يسجّلها على جيبه أو يسيبها.
create or replace function public.zad_errand_approve(p_handoff uuid, p_ok boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); h public.zad_agent_handoffs%rowtype; r jsonb;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_ok is null then return jsonb_build_object('ok', false, 'reason', 'invalid_input'); end if;
  select * into h from public.zad_agent_handoffs where id = p_handoff for update;
  if not found or h.handoff_kind <> 'errand'
     or not public.zad_holds_responsibility(h.family_id, v_me, 'house_money', h.house_amount) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if h.status <> 'awaiting_approval' then
    return jsonb_build_object('ok', true, 'already', true, 'status', h.status);
  end if;
  if not p_ok then
    update public.zad_agent_handoffs set status = 'approval_declined', approved_by = v_me, house_amount = null,
           paid_from = null where id = h.id;
    return jsonb_build_object('ok', true, 'status', 'approval_declined');
  end if;
  r := public.zad_errand_record(h, v_me, h.house_amount, h.item_name, h.item_qty);
  if coalesce((r ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'reason', coalesce(r ->> 'reason', 'purchase_failed'));
  end if;
  update public.zad_agent_handoffs set status = 'done', approved_by = v_me, paid_by = v_me, done_at = now(),
         for_user = coalesce(h.for_user, h.from_user_id) where id = h.id;
  return jsonb_build_object('ok', true, 'status', 'done', 'paid_from', 'house');
end;
$$;
revoke all on function public.zad_errand_approve(uuid, boolean) from public, anon;
grant execute on function public.zad_errand_approve(uuid, boolean) to authenticated;

-- ── اللي يشوفه كل واحد ──────────────────────────────────────────────────────

-- طلباتي (اللي بعتها أو اتبعتتلي) + اللي مستني موافقتي على فلوس البيت. مبلغ الجيب مابيظهرش لحد (مش متخزن هنا).
-- role: sent | received | approve.
create or replace function public.zad_errand_inbox()
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(jsonb_agg(j order by at desc), '[]'::jsonb) from (
    select h.created_at as at, jsonb_build_object(
      'id', h.id, 'status', h.status,
      'role', case when h.to_user_id = auth.uid() then 'received'
                   when h.from_user_id = auth.uid() then 'sent' else 'approve' end,
      'text', h.payload ->> 'message', 'item', h.item_name, 'qty', h.item_qty,
      'paid_from', h.paid_from, 'house_amount', h.house_amount, 'alt_item', h.alt_item,
      'from_alias', (select alias from public.family_members where family_id = h.family_id and user_id = h.from_user_id limit 1),
      'to_alias', (select alias from public.family_members where family_id = h.family_id and user_id = h.to_user_id limit 1),
      'done_at', h.done_at, 'created_at', h.created_at) as j
    from public.zad_agent_handoffs h
   where h.handoff_kind = 'errand' and h.created_at > now() - interval '14 days'
     and (h.from_user_id = auth.uid() or h.to_user_id = auth.uid()
          or (h.status = 'awaiting_approval'
              and public.zad_holds_responsibility(h.family_id, auth.uid(), 'house_money', h.house_amount)))
   order by h.created_at desc limit 30) s;
$$;
revoke all on function public.zad_errand_inbox() from public, anon;
grant execute on function public.zad_errand_inbox() to authenticated;

-- An open errand is part of the home's state (the brain must not ask for the same item twice):
-- a change to zad_agent_handoffs marks the whole family's home state dirty, like the pantry does.
do $$
begin
  if to_regprocedure('public.zad_home_state_touch()') is not null then
    drop trigger if exists zad_home_state_touch on public.zad_agent_handoffs;
    create trigger zad_home_state_touch after insert or update or delete on public.zad_agent_handoffs
      for each row execute function public.zad_home_state_touch();
  end if;
end
$$;
