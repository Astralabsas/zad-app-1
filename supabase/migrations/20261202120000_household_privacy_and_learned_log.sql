-- E28 بنود ٥ و٦: خصوصية البيت + الحارس من الغلط الصامت. السيرفر بس، والكتابة كلها من الباب الوحيد (zad_commit_intent).
--
--  الخصوصية (٥):
--   * اللي مش معروف = خاص. مفيش صف في zad_notification_sharing = مقفول، والتطبيق يسأل مرة واحدة (zad_notification_sharing_questions).
--     مفيش افتراض عن شكل العيلة: مفيش «الأب بيشوف» ولا «الأم بتشوف». القرار قرار صاحب الإشعارات وبس، لكل فرد لوحده.
--   * zad_notification_visible(owner, viewer): صاحب الحساب دايماً، وغيره بشرط: نفس العيلة + صاحب الإشعارات سمح + المشاهد مش قاصر.
--     القاصر مايشوفش إشعارات حد تاني أبداً، حتى لو في صف سماح (والباب بيرفض السماح له أصلاً).
--   * zad_view_notification_items(owner): العرض الوحيد لغير صاحب الحساب. عناوين وأنواع ومواعيد بس: من غير نص خام ولا مبالغ ولا روابط ولا أكواد.
--   * «انسَ ده» = learned.forget: بيمسح المشتق (أحداث الحياة، العروض، اقتراحات المعاملات اللي ماتأكدتش، الاقتراحات المعلّقة) ويفضّي
--     نص الإشعار نفسه (العنوان والنص والتوكنز). صف الإشعار بيفضل بالـhash بس عشان نفس الإشعار لو اتبعت تاني مايتعالجش من الأول.
--     المعاملة اللي اتأكدت بإيد العميل (posted) مابتتمسحش من هنا: دي فلوسه، وتتشال من شاشة المعاملات. مفيش تراجع للنسيان (ده المقصود).
--     بشري بس (source=manual).
--  الغلط الصامت (٦):
--   * مستوى الثقة الظاهر: zad_confidence_level(source, conf) = high|medium|low. said=high، observed=medium، inferred=low، ومع رقم ثقة بيتقسم ٠٫٨٥/٠٫٦.
--   * أي حاجة مالية اتعلّمت (money/subscription/debt/obligation: logged/updated/deleted/added) من غير ضغطة العميل بتتقيّد معلّقة
--     (learned.propose ⇒ zad_learned_pending) ومابتتحسبش. learned.confirm بشري بس (source=manual) وبينفّذ النية الأصلية من الباب نفسه.
--     النموذج والـcron والبنك مايقدروش يأكّدوا.
--   * سجل «اتعلّمت إيه» (zad_what_i_learned): كل فعل متعلّم بيتسجّل في agent_actions فيتراجع بـzad_agent_undo:
--     السمات (trait_set / trait_reinforced / trait_end: التجديد بيرجّع last_seen_at القديم، وإنهاء السمة بيفتحها)، التصنيفات،
--     التأكيدات المالية (بترجّع الصف المالي نفسه)، وقرار الخصوصية.
--   * النسخ المتضمّنة: zad_commit_intent = 20261202100000 + 'learned'، zad_agent_undo = 20261202100000 + السمات وقرار الخصوصية،
--     zad_commit_my_intent = 20261201050000 + learned.confirm/reject/forget/share_set، zad_intent_trait = 20261202110000 + تسجيل الأفعال.

create or replace function public.zad_learned_action(p_uid uuid, p_tool text, p_input jsonb, p_table text, p_id uuid,
                                                     p_prev jsonb, p_new jsonb, p_summary text)
returns uuid
language plpgsql
set search_path = public
as $fn$
declare
  v_id uuid;
begin
  if to_regclass('public.agent_actions') is null then
    return null;
  end if;
  insert into public.agent_actions (user_id, source, tool_name, input, target_table, target_id, previous_state, new_state, status, result_summary)
  values (p_uid, 'event', p_tool, coalesce(p_input, '{}'::jsonb), p_table, p_id, p_prev, p_new, 'applied', p_summary)
  returning id into v_id;
  return v_id;
end;
$fn$;
revoke all on function public.zad_learned_action(uuid, text, jsonb, text, uuid, jsonb, jsonb, text) from public, anon, authenticated, service_role;

create or replace function public.zad_confidence_level(p_source text, p_conf numeric)
returns text
language sql
immutable
set search_path = public
as $fn$
  select case
    when p_source = 'said' then 'high'
    when p_conf is not null then case when p_conf >= 0.85 then 'high' when p_conf >= 0.6 then 'medium' else 'low' end
    when p_source = 'observed' then 'medium'
    else 'low'
  end
$fn$;
grant execute on function public.zad_confidence_level(text, numeric) to authenticated, service_role;

-- ── الجداول ─────────────────────────────────────────────────────────────────────────────────────────────
create table if not exists public.zad_learned_pending (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  member_id uuid,
  intent_kind text not null,
  intent_payload jsonb not null,
  summary text not null check (char_length(summary) between 2 and 200),
  confidence numeric check (confidence is null or confidence between 0 and 1),
  source_ref text check (source_ref is null or char_length(source_ref) <= 200),
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'rejected')),
  decided_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists zad_learned_pending_user_idx on public.zad_learned_pending (user_id, status, created_at desc);
alter table public.zad_learned_pending enable row level security;
drop policy if exists learned_pending_select_own on public.zad_learned_pending;
create policy learned_pending_select_own on public.zad_learned_pending for select using (auth.uid() = user_id);
revoke all on table public.zad_learned_pending from public, anon, authenticated;
grant select on table public.zad_learned_pending to authenticated;

create table if not exists public.zad_notification_sharing (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  viewer_user_id uuid not null references auth.users(id) on delete cascade,
  allowed boolean not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint zad_notification_sharing_not_self check (user_id <> viewer_user_id),
  constraint zad_notification_sharing_one unique (user_id, viewer_user_id)
);
alter table public.zad_notification_sharing enable row level security;
drop policy if exists notification_sharing_select_own on public.zad_notification_sharing;
create policy notification_sharing_select_own on public.zad_notification_sharing for select using (auth.uid() = user_id);
revoke all on table public.zad_notification_sharing from public, anon, authenticated;
grant select on table public.zad_notification_sharing to authenticated;

-- ── مين يشوف إشعارات مين ────────────────────────────────────────────────────────────────────────────────
create or replace function public.zad_notification_visible(p_owner uuid, p_viewer uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $fn$
  select p_owner is not null and p_viewer is not null and (
    p_owner = p_viewer
    or (
      not public.zad_is_minor_user(p_viewer)
      and exists (select 1 from public.zad_notification_sharing s
                   where s.user_id = p_owner and s.viewer_user_id = p_viewer and s.allowed)
      and exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                   where a.user_id = p_owner and b.user_id = p_viewer)
    )
  )
$fn$;
revoke all on function public.zad_notification_visible(uuid, uuid) from public, anon, authenticated;
grant execute on function public.zad_notification_visible(uuid, uuid) to service_role;

create or replace function public.zad_view_notification_items(p_owner uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_me uuid := auth.uid();
  v_owner uuid := coalesce(p_owner, auth.uid());
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  if not public.zad_notification_visible(v_owner, v_me) then
    return jsonb_build_object('ok', false, 'reason', 'private');
  end if;
  return jsonb_build_object('ok', true, 'owner', v_owner,
    'life_events', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'title', e.title,
                                                                'event_at', e.event_at, 'place', e.place, 'status', e.status)
                                              order by e.created_at desc)
                               from (select * from public.zad_life_events where user_id = v_owner order by created_at desc limit 50) e), '[]'::jsonb),
    'offers', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'item', o.item, 'store', o.store, 'expires_at', o.expires_at)
                                         order by o.created_at desc)
                          from (select * from public.zad_notification_offers where user_id = v_owner order by created_at desc limit 50) o), '[]'::jsonb));
end;
$fn$;
revoke all on function public.zad_view_notification_items(uuid) from public, anon;
grant execute on function public.zad_view_notification_items(uuid) to authenticated;

-- أسئلة «تسمح لـ...؟» اللي لسه ماتجاوبتش (مرة واحدة لكل فرد). القاصر مابيتسألش عليه: الجواب دايماً لأ.
create or replace function public.zad_notification_sharing_questions()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  return jsonb_build_object('ok', true, 'ask', coalesce((
    select jsonb_agg(jsonb_build_object('viewer_user_id', q.user_id, 'role', q.role))
      from (select distinct b.user_id, b.role
              from public.family_members a join public.family_members b on b.family_id = a.family_id
             where a.user_id = v_me and b.user_id <> v_me and b.user_id is not null
               and not public.zad_is_minor_user(b.user_id)
               and not exists (select 1 from public.zad_notification_sharing s where s.user_id = v_me and s.viewer_user_id = b.user_id)) q
  ), '[]'::jsonb));
end;
$fn$;
revoke all on function public.zad_notification_sharing_questions() from public, anon;
grant execute on function public.zad_notification_sharing_questions() to authenticated;

-- ── سجل «اتعلّمت إيه» + المعلّق للتأكيد ────────────────────────────────────────────────────────────────
create or replace function public.zad_what_i_learned(p_limit int default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  return jsonb_build_object('ok', true,
    'pending', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'summary', p.summary, 'intent_kind', p.intent_kind,
                                'amount', p.intent_payload -> 'amount', 'confidence', p.confidence,
                                'confidence_level', public.zad_confidence_level(null, p.confidence),
                                'needs_confirmation', true, 'created_at', p.created_at) order by p.created_at desc)
                           from public.zad_learned_pending p where p.user_id = v_me and p.status = 'pending'), '[]'::jsonb),
    'log', coalesce((select jsonb_agg(s.x order by s.sq desc)
                       from (select a.seq as sq,
                                    jsonb_build_object('action_id', a.id, 'tool', a.tool_name, 'summary', a.result_summary, 'status', a.status,
                                      'undoable', a.status = 'applied', 'at', a.created_at,
                                      'confidence_level', coalesce(a.input ->> 'confidence_level',
                                        case when a.tool_name like 'trait\_%' then public.zad_confidence_level(a.input ->> 'source', null) else 'high' end)) as x
                               from public.agent_actions a
                              where a.user_id = v_me
                                and a.tool_name in ('trait_set', 'trait_reinforced', 'trait_end', 'purchase_rated', 'learned_confirmed', 'notification_share_set')
                              order by a.seq desc
                              limit greatest(1, least(coalesce(p_limit, 50), 200))) s), '[]'::jsonb));
end;
$fn$;
revoke all on function public.zad_what_i_learned(int) from public, anon;
grant execute on function public.zad_what_i_learned(int) to authenticated;

-- ── مجال learned في الباب ──────────────────────────────────────────────────────────────────────────────
--   learned.propose   {intent_kind, intent_payload, summary, confidence?, source_ref?, member_id?}  معلّق، مابيكتبش في الفلوس.
--   learned.confirm   {pending_id}  بشري بس. بينفّذ النية من الباب ويسجّل فعل قابل للتراجع على الصف المالي.
--   learned.reject    {pending_id}  بشري بس.
--   learned.forget    {ingest_event_id | package_name | pending_id}  بشري بس. مسح حقيقي.
--   learned.share_set {viewer_user_id, allow}  بشري بس. قرار الخصوصية، بيتراجع.
-- الباب بيحقن _source (المصدر الحقيقي) في الـpayload للمجال ده بس، وأي _source جاي من العميل بيتكتب عليه.
create or replace function public.zad_intent_learned(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_src text := coalesce(p_payload ->> '_source', '');
  v_p jsonb := p_payload - '_source';
  v_ik text;
  v_ip jsonb;
  v_summary text;
  v_conf numeric;
  v_ref text;
  v_member uuid;
  v_pid uuid;
  v_row public.zad_learned_pending%rowtype;
  v_new public.zad_learned_pending%rowtype;
  v_inner jsonb;
  v_inner_row uuid;
  v_table text;
  v_action uuid;
  v_ids uuid[];
  v_n1 int := 0; v_n2 int := 0; v_n3 int := 0; v_n4 int := 0; v_n5 int := 0;
  v_viewer uuid;
  v_allow boolean;
  v_old public.zad_notification_sharing%rowtype;
  v_shr public.zad_notification_sharing%rowtype;
  v_existed boolean;
begin
  if p_kind not in ('learned.propose', 'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind = 'learned.propose' then
    v_ik := btrim(coalesce(v_p ->> 'intent_kind', ''));
    if v_ik not in ('money.logged', 'money.updated', 'money.deleted', 'subscription.added', 'subscription.updated', 'subscription.deleted',
                    'debt.added', 'debt.updated', 'debt.deleted', 'obligation.added', 'obligation.updated', 'obligation.deleted') then
      return jsonb_build_object('ok', false, 'reason', 'not_money_kind');
    end if;
    v_ip := v_p -> 'intent_payload';
    if v_ip is null or jsonb_typeof(v_ip) <> 'object' then
      return jsonb_build_object('ok', false, 'reason', 'bad_intent_payload');
    end if;
    v_summary := btrim(coalesce(v_p ->> 'summary', ''));
    if char_length(v_summary) < 2 or char_length(v_summary) > 200 then
      return jsonb_build_object('ok', false, 'reason', 'summary_invalid');
    end if;
    begin
      v_conf := (v_p ->> 'confidence')::numeric;
    exception when others then
      return jsonb_build_object('ok', false, 'reason', 'bad_confidence');
    end;
    if v_conf is not null and v_conf not between 0 and 1 then
      return jsonb_build_object('ok', false, 'reason', 'bad_confidence');
    end if;
    v_ref := nullif(btrim(coalesce(v_p ->> 'source_ref', '')), '');
    if v_ref is not null and char_length(v_ref) > 200 then
      return jsonb_build_object('ok', false, 'reason', 'bad_source_ref');
    end if;
    if nullif(btrim(coalesce(v_p ->> 'member_id', '')), '') is not null then
      begin
        v_member := (v_p ->> 'member_id')::uuid;
      exception when others then
        v_member := null;
      end;
      if v_member is null or not exists (select 1 from public.zad_household_members where id = v_member and user_id = p_uid and archived_at is null) then
        return jsonb_build_object('ok', false, 'reason', 'member_not_found');
      end if;
    end if;
    insert into public.zad_learned_pending (user_id, member_id, intent_kind, intent_payload, summary, confidence, source_ref)
    values (p_uid, v_member, v_ik, v_ip, v_summary, v_conf, v_ref) returning * into v_new;
    return jsonb_build_object('ok', true, 'row_id', v_new.id, 'payload', jsonb_build_object(
      'row_id', v_new.id, 'status', 'pending', 'intent_kind', v_ik, 'needs_confirmation', true,
      'confidence_level', public.zad_confidence_level(null, v_conf), 'before', null::jsonb, 'after', to_jsonb(v_new)));
  end if;

  -- كل اللي بعد كده قرار بشري: النموذج والـcron والبنك مايقدروش.
  if v_src <> 'manual' then
    return jsonb_build_object('ok', false, 'reason', 'needs_human');
  end if;

  if p_kind in ('learned.confirm', 'learned.reject') or (p_kind = 'learned.forget' and nullif(btrim(coalesce(v_p ->> 'pending_id', '')), '') is not null) then
    begin
      v_pid := (v_p ->> 'pending_id')::uuid;
    exception when others then
      v_pid := null;
    end;
    if v_pid is null then
      return jsonb_build_object('ok', false, 'reason', 'pending_not_found');
    end if;
    select * into v_row from public.zad_learned_pending where id = v_pid and user_id = p_uid for update;
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'pending_not_found');
    end if;

    if p_kind = 'learned.forget' then
      delete from public.zad_learned_pending where id = v_pid;
      return jsonb_build_object('ok', true, 'row_id', null, 'payload', jsonb_build_object('forgotten', jsonb_build_object('pending', 1)));
    end if;

    if v_row.status <> 'pending' then
      return jsonb_build_object('ok', false, 'reason', 'already_decided');
    end if;

    if p_kind = 'learned.reject' then
      update public.zad_learned_pending set status = 'rejected', decided_at = now() where id = v_pid returning * into v_new;
      return jsonb_build_object('ok', true, 'row_id', v_new.id, 'payload', jsonb_build_object(
        'row_id', v_new.id, 'status', 'rejected', 'before', to_jsonb(v_row), 'after', to_jsonb(v_new)));
    end if;

    -- confirm: النية الأصلية بتتنفّذ من الباب نفسه بمفتاح ثابت (إعادة الضغط = نفس النتيجة).
    v_inner := public.zad_commit_intent(
      jsonb_build_object('user_id', p_uid, 'kind', v_row.intent_kind, 'client_event_id', 'learned:' || v_row.id::text,
                         'source', 'manual', 'payload', v_row.intent_payload, 'occurred_at', p_occurred)
      || case when v_row.member_id is null then '{}'::jsonb else jsonb_build_object('member_id', v_row.member_id) end);
    if (v_inner ->> 'ok')::boolean is not true then
      return jsonb_build_object('ok', false, 'reason', 'intent_refused', 'detail', jsonb_build_object('reason', v_inner ->> 'reason'));
    end if;
    update public.zad_learned_pending set status = 'confirmed', decided_at = now() where id = v_pid returning * into v_new;

    begin
      v_inner_row := (v_inner ->> 'row_id')::uuid;
    exception when others then
      v_inner_row := null;
    end;
    v_table := case split_part(v_row.intent_kind, '.', 1)
      when 'money' then 'zad_transactions' when 'subscription' then 'zad_subscriptions'
      when 'debt' then 'zad_debts' when 'obligation' then 'zad_obligations' else null end;
    if v_inner_row is not null and v_table is not null and coalesce((v_inner ->> 'duplicate')::boolean, false) is not true
       and (nullif(v_inner -> 'before', 'null'::jsonb) is not null or nullif(v_inner -> 'after', 'null'::jsonb) is not null) then
      v_action := public.zad_learned_action(p_uid, 'learned_confirmed',
        jsonb_build_object('pending_id', v_row.id, 'intent_kind', v_row.intent_kind,
                           'confidence_level', public.zad_confidence_level(null, v_row.confidence)),
        v_table, v_inner_row, nullif(v_inner -> 'before', 'null'::jsonb), nullif(v_inner -> 'after', 'null'::jsonb),
        'أكّدت: ' || v_row.summary);
    end if;
    return jsonb_build_object('ok', true, 'row_id', v_inner_row, 'payload', jsonb_build_object(
      'row_id', v_inner_row, 'pending_id', v_row.id, 'status', 'confirmed', 'intent_kind', v_row.intent_kind,
      'action_id', v_action, 'before', to_jsonb(v_row), 'after', to_jsonb(v_new)));
  end if;

  if p_kind = 'learned.forget' then
    begin
      if nullif(btrim(coalesce(v_p ->> 'ingest_event_id', '')), '') is not null then
        select array_agg(id) into v_ids from public.zad_notification_ingest_events
         where user_id = p_uid and id = (v_p ->> 'ingest_event_id')::uuid;
        v_ref := v_p ->> 'ingest_event_id';
      elsif nullif(btrim(coalesce(v_p ->> 'package_name', '')), '') is not null then
        select array_agg(id) into v_ids from public.zad_notification_ingest_events
         where user_id = p_uid and package_name = btrim(v_p ->> 'package_name');
        v_ref := btrim(v_p ->> 'package_name');
      else
        return jsonb_build_object('ok', false, 'reason', 'forget_scope_missing');
      end if;
    exception when invalid_text_representation then
      return jsonb_build_object('ok', false, 'reason', 'forget_scope_missing');
    end;
    v_ids := coalesce(v_ids, '{}'::uuid[]);
    delete from public.zad_life_events where user_id = p_uid and ingest_event_id = any (v_ids);
    get diagnostics v_n1 = row_count;
    delete from public.zad_notification_offers where user_id = p_uid and ingest_event_id = any (v_ids);
    get diagnostics v_n2 = row_count;
    delete from public.zad_transaction_proposals where user_id = p_uid and source_event_id = any (v_ids) and status <> 'posted';
    get diagnostics v_n3 = row_count;
    delete from public.zad_learned_pending
     where user_id = p_uid and (source_ref = v_ref or source_ref = any (select x::text from unnest(v_ids) x));
    get diagnostics v_n4 = row_count;
    update public.zad_notification_ingest_events
       set title = null, body = '', fuzzy_tokens = null, client_classification = null
     where user_id = p_uid and id = any (v_ids);
    get diagnostics v_n5 = row_count;
    if v_n1 + v_n2 + v_n3 + v_n4 + v_n5 = 0 then
      return jsonb_build_object('ok', false, 'reason', 'nothing_to_forget');
    end if;
    return jsonb_build_object('ok', true, 'row_id', null, 'payload', jsonb_build_object('forgotten', jsonb_build_object(
      'life_events', v_n1, 'offers', v_n2, 'proposals', v_n3, 'pending', v_n4, 'notifications_scrubbed', v_n5)));
  end if;

  -- learned.share_set
  begin
    v_viewer := (v_p ->> 'viewer_user_id')::uuid;
  exception when others then
    v_viewer := null;
  end;
  if v_viewer is null or v_viewer = p_uid then
    return jsonb_build_object('ok', false, 'reason', 'viewer_invalid');
  end if;
  if v_p ->> 'allow' not in ('true', 'false') or v_p ->> 'allow' is null then
    return jsonb_build_object('ok', false, 'reason', 'allow_invalid');
  end if;
  v_allow := (v_p ->> 'allow')::boolean;
  if not exists (select 1 from public.family_members a join public.family_members b on b.family_id = a.family_id
                  where a.user_id = p_uid and b.user_id = v_viewer) then
    return jsonb_build_object('ok', false, 'reason', 'viewer_not_in_family');
  end if;
  if v_allow and public.zad_is_minor_user(v_viewer) then
    return jsonb_build_object('ok', false, 'reason', 'viewer_is_minor');
  end if;
  select * into v_old from public.zad_notification_sharing where user_id = p_uid and viewer_user_id = v_viewer for update;
  v_existed := found;
  if v_existed and v_old.allowed = v_allow then
    return jsonb_build_object('ok', true, 'row_id', v_old.id, 'payload', jsonb_build_object(
      'row_id', v_old.id, 'allowed', v_allow, 'unchanged', true, 'before', to_jsonb(v_old), 'after', to_jsonb(v_old)));
  end if;
  if v_existed then
    update public.zad_notification_sharing set allowed = v_allow, updated_at = now() where id = v_old.id returning * into v_shr;
  else
    insert into public.zad_notification_sharing (user_id, viewer_user_id, allowed) values (p_uid, v_viewer, v_allow) returning * into v_shr;
  end if;
  v_action := public.zad_learned_action(p_uid, 'notification_share_set', jsonb_build_object('viewer_user_id', v_viewer, 'allow', v_allow),
    'zad_notification_sharing', v_shr.id, case when v_existed then to_jsonb(v_old) else null end, to_jsonb(v_shr),
    case when v_allow then 'سمحت لفرد من العيلة يشوف إشعاراتي' else 'قفلت إشعاراتي عن فرد من العيلة' end);
  return jsonb_build_object('ok', true, 'row_id', v_shr.id, 'payload', jsonb_build_object(
    'row_id', v_shr.id, 'allowed', v_allow, 'action_id', v_action,
    'before', case when v_existed then to_jsonb(v_old) else null end, 'after', to_jsonb(v_shr)));
end;
$fn$;
revoke all on function public.zad_intent_learned(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- ── zad_intent_trait: نسخة 20261202110000 + تسجيل الأفعال المتعلّمة ──────────────────────────────────────
create or replace function public.zad_intent_trait(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_member uuid;
  v_trait text := nullif(btrim(coalesce(p_payload ->> 'trait', '')), '');
  v_source text;
  v_starts date;
  v_ends date;
  v_row public.zad_household_traits%rowtype;
  v_row_id uuid;
begin
  if p_kind not in ('trait.set', 'trait.end') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if v_trait is null or v_trait not in ('breadwinner', 'elder', 'alone', 'has_minor', 'travelling', 'newlywed', 'student_abroad', 'single_parent') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_trait');
  end if;
  begin
    v_member := (v_payload ->> 'member_id')::uuid;
  exception when others then
    v_member := null;
  end;
  if v_member is null or not exists (
    select 1 from public.zad_household_members where id = v_member and user_id = p_uid and archived_at is null
  ) then
    return jsonb_build_object('ok', false, 'reason', 'member_not_in_household');
  end if;

  select * into v_row from public.zad_household_traits
   where member_id = v_member and user_id = p_uid and trait = v_trait and ends_on is null for update;

  if p_kind = 'trait.set' then
    v_source := v_payload ->> 'source';
    if v_source is null or v_source not in ('said', 'observed', 'inferred') then
      return jsonb_build_object('ok', false, 'reason', 'bad_source');
    end if;
    if nullif(btrim(coalesce(v_payload ->> 'starts_on', '')), '') is not null then
      begin
        v_starts := left(btrim(v_payload ->> 'starts_on'), 10)::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'trait_date_invalid');
      end;
    end if;
    if v_row.id is not null then
      -- E28-1: سمة مفتوحة اتكررت من السلوك (observed/inferred) = تأكيد جديد بيجدّد وزنها، مش خطأ. اللي قاله العميل مابيتكررش.
      if v_source in ('observed', 'inferred') and v_row.source <> 'said' then
        update public.zad_household_traits
           set last_seen_at = now(),
               source = case when v_source = 'observed' then 'observed' else source end
         where id = v_row.id;
        v_row_id := v_row.id;
        v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'reinforced', true, 'before', to_jsonb(v_row),
          'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
        -- تجديد أقدم من يوم بس بيتسجّل (غير كده ضوضاء)، وبيتراجع بإرجاع last_seen_at القديم.
        if v_row.last_seen_at < now() - interval '1 day' then
          v_payload := v_payload || jsonb_build_object('action_id', public.zad_learned_action(p_uid, 'trait_reinforced',
            jsonb_build_object('trait', v_trait, 'source', v_row.source), 'zad_household_traits', v_row_id, to_jsonb(v_row),
            v_payload -> 'after', 'جدّدت ثقتي في «' || v_trait || '»'));
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
      end if;
      return jsonb_build_object('ok', false, 'reason', 'trait_already_open');
    end if;
    insert into public.zad_household_traits (user_id, member_id, trait, starts_on, source)
    values (p_uid, v_member, v_trait, coalesce(v_starts, current_date), v_source)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null::jsonb,
      'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
    v_payload := v_payload || jsonb_build_object('action_id', public.zad_learned_action(p_uid, 'trait_set',
      jsonb_build_object('trait', v_trait, 'source', v_source), 'zad_household_traits', v_row_id, null::jsonb,
      v_payload -> 'after', 'اتعلّمت «' || v_trait || '»'));
  else
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'trait_not_open');
    end if;
    if nullif(btrim(coalesce(v_payload ->> 'ends_on', '')), '') is not null then
      begin
        v_ends := left(btrim(v_payload ->> 'ends_on'), 10)::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'trait_date_invalid');
      end;
    end if;
    v_ends := coalesce(v_ends, greatest(current_date, v_row.starts_on));
    if v_ends < v_row.starts_on then
      return jsonb_build_object('ok', false, 'reason', 'trait_date_invalid');
    end if;
    update public.zad_household_traits set ends_on = v_ends where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
    v_payload := v_payload || jsonb_build_object('action_id', public.zad_learned_action(p_uid, 'trait_end',
      jsonb_build_object('trait', v_trait, 'source', v_row.source), 'zad_household_traits', v_row_id, to_jsonb(v_row),
      v_payload -> 'after', 'قفلت «' || v_trait || '»'));
  end if;

  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

-- ── الباب: نسخة 20261202100000 + learned ─────────────────────────────────────────────────────────────────
create or replace function public.zad_commit_intent(p_intent jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_claims jsonb := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb;
  v_uid uuid := auth.uid();
  v_kind text := p_intent ->> 'kind';
  v_cid text := p_intent ->> 'client_event_id';
  v_source text := coalesce(p_intent ->> 'source', 'model');
  v_payload jsonb := coalesce(p_intent -> 'payload', '{}'::jsonb);
  v_conf numeric;
  v_occurred timestamptz;
  v_member uuid;
  v_existing public.zad_events%rowtype;
  v_reason text;
  v_res jsonb;
  v_event_id uuid;
  v_trace text := nullif(btrim(coalesce(p_intent ->> 'trace_id', '')), '');
begin
  -- trace_id اختياري: لو شكله غلط بنتجاهله (التتبّع مايوقّفش كتابة).
  if v_trace is not null and length(v_trace) not between 8 and 64 then
    v_trace := null;
  end if;

  -- مين: JWT العميل لو موجود، وإلا (السيرفر) user_id اللي في النية. JWT عميل من غير sub = مرفوض.
  if v_uid is null then
    if v_claims ->> 'role' in ('authenticated', 'anon') then
      return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
    end if;
    begin
      v_uid := (p_intent ->> 'user_id')::uuid;
    exception when others then
      v_uid := null;
    end;
  end if;
  if v_uid is null or not exists (select 1 from auth.users where id = v_uid) then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;

  -- الشكل: النوع (بادئة مجال معروف — النوع نفسه بتراجعه دالة المجال)، مفتاح التكرار، المصدر، الثقة، الوقت، الفرد.
  if v_kind is null or split_part(v_kind, '.', 1) not in ('inventory', 'shopping', 'pharmacy', 'money', 'subscription', 'debt',
                                                           'obligation', 'maintenance', 'document', 'appointment', 'settings', 'goal', 'trait', 'profile', 'family', 'purchase', 'learned') then
    v_reason := 'unknown_kind';
  elsif v_cid is null or length(v_cid) not between 1 and 100 then
    v_reason := 'bad_client_event_id';
  elsif v_source not in ('manual', 'receipt', 'bank', 'model', 'cron') then
    v_reason := 'bad_source';
  elsif jsonb_typeof(v_payload) <> 'object' then
    v_reason := 'bad_payload';
  end if;
  if v_reason is null then
    begin
      v_conf := (p_intent ->> 'confidence')::numeric;
      v_occurred := coalesce((p_intent ->> 'occurred_at')::timestamptz, now());
    exception when others then
      v_reason := 'bad_shape';
    end;
  end if;
  if v_reason is null and v_conf is not null and v_conf not between 0 and 1 then
    v_reason := 'bad_confidence';
  end if;
  if v_reason is null then
    if p_intent ? 'member_id' then
      begin
        v_member := (p_intent ->> 'member_id')::uuid;
      exception when others then
        v_member := null;
      end;
      if v_member is null or not exists (
        select 1 from public.zad_household_members where id = v_member and user_id = v_uid and archived_at is null
      ) then
        v_reason := 'member_not_in_household';
      end if;
    else
      v_member := public.zad_self_member(v_uid);
    end if;
  end if;
  if v_reason is not null then
    insert into public.zad_guard_events (user_id, kind, reason, source, intent)
    values (v_uid, coalesce(v_kind, '?'), v_reason, v_source, p_intent);
    return jsonb_build_object('ok', false, 'reason', v_reason);
  end if;

  -- تكرار: نفس النتيجة.
  select * into v_existing from public.zad_events where user_id = v_uid and client_event_id = v_cid;
  if found then
    return jsonb_build_object('ok', true, 'duplicate', true, 'event_id', v_existing.id, 'kind', v_existing.kind,
      'row_id', v_existing.payload ->> 'row_id');
  end if;

  -- القيود والكتابة في دالة المجال، والحدث معاها. لو نفس المفتاح اتكتب في نفس اللحظة من طلب تاني: الكتابة بتترجع
  -- ونرجّع نتيجته.
  begin
    -- if/elsif مش case: case بيحضّر كل النداءات مرة واحدة ويقع لو دالة مجال لسه مش موجودة.
    if split_part(v_kind, '.', 1) = 'inventory' then
      v_res := public.zad_intent_inventory(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'shopping' then
      v_res := public.zad_intent_shopping(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'pharmacy' then
      v_res := public.zad_intent_pharmacy(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'money' then
      v_res := public.zad_intent_money(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'subscription' then
      v_res := public.zad_intent_subscription(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'debt' then
      v_res := public.zad_intent_debt(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'obligation' then
      v_res := public.zad_intent_obligation(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'maintenance' then
      v_res := public.zad_intent_maintenance(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'document' then
      v_res := public.zad_intent_document(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'appointment' then
      v_res := public.zad_intent_appointment(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'settings' then
      v_res := public.zad_intent_settings(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'goal' then
      v_res := public.zad_intent_goal(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'trait' then
      v_res := public.zad_intent_trait(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'profile' then
      v_res := public.zad_intent_profile(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'family' then
      v_res := public.zad_intent_family(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'purchase' then
      v_res := public.zad_intent_purchase(v_uid, v_kind, v_payload, v_occurred);
    elsif split_part(v_kind, '.', 1) = 'learned' then
      v_res := public.zad_intent_learned(v_uid, v_kind, v_payload || jsonb_build_object('_source', v_source), v_occurred);
    end if;
    if (v_res ->> 'ok')::boolean is not true then
      v_reason := coalesce(v_res ->> 'reason', 'refused');
    else
      v_payload := v_res -> 'payload';
      insert into public.zad_events (user_id, member_id, client_event_id, kind, payload, occurred_at, source, confidence, trace_id)
      values (v_uid, v_member, v_cid, v_kind, v_payload, v_occurred, v_source, v_conf, v_trace)
      returning id into v_event_id;
    end if;
  exception when unique_violation then
    select * into v_existing from public.zad_events where user_id = v_uid and client_event_id = v_cid;
    if not found then
      raise;
    end if;
    return jsonb_build_object('ok', true, 'duplicate', true, 'event_id', v_existing.id, 'kind', v_existing.kind,
      'row_id', v_existing.payload ->> 'row_id');
  end;

  if v_reason is not null then
    insert into public.zad_guard_events (user_id, kind, reason, source, intent)
    values (v_uid, v_kind, v_reason, v_source, p_intent);
    return jsonb_build_object('ok', false, 'reason', v_reason, 'detail', v_res -> 'detail');
  end if;

  return jsonb_build_object('ok', true, 'duplicate', false, 'event_id', v_event_id, 'kind', v_kind,
    'row_id', v_res -> 'row_id', 'before', v_payload -> 'before', 'after', v_payload -> 'after', 'payload', v_payload);
end;
$fn$;

revoke all on function public.zad_commit_intent(jsonb) from public, anon, authenticated;
grant execute on function public.zad_commit_intent(jsonb) to service_role;

-- ── التراجع: نسخة 20261202100000 + السمات وقرار الخصوصية ──────────────────────────────────────────────────
create or replace function public.zad_agent_undo(p_action_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_uid uuid := auth.uid();
  v_act public.agent_actions%rowtype;
  v_owner_col text;
  v_set text;
  v_rows int;
  v_newer int;
  v_scope text;
  v_exists boolean;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;

  if p_action_id is null then
    select * into v_act from public.agent_actions
     where user_id = v_uid and status = 'applied' and target_table is not null and target_id is not null
     order by seq desc limit 1;
  else
    select * into v_act from public.agent_actions
     where id = p_action_id and user_id = v_uid;
  end if;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'no_action_to_undo');
  end if;
  if v_act.status = 'undone' then
    return jsonb_build_object('ok', false, 'error', 'already_undone');
  end if;
  if v_act.status = 'rejected' then
    return jsonb_build_object('ok', false, 'error', 'action_never_applied');
  end if;
  if v_act.target_table is null or v_act.target_id is null then
    return jsonb_build_object('ok', false, 'error', 'action_not_undoable');
  end if;

  v_owner_col := case v_act.target_table
    when 'zad_transactions'      then 'user_id'
    when 'zad_inventory'         then 'user_id'
    when 'zad_pharmacy_items'    then 'user_id'
    when 'zad_pharmacy_doses'    then 'user_id'
    when 'zad_shopping_list'     then 'user_id'
    when 'zad_obligations'       then 'user_id'
    when 'zad_subscriptions'     then 'user_id'
    when 'zad_debts'             then 'user_id'
    when 'zad_maintenance_items' then 'user_id'
    when 'zad_documents'         then 'user_id'
    when 'zad_appointments'      then 'user_id'
    when 'zad_memory'            then 'user_id'
    when 'zad_category_budgets'  then 'user_id'
    when 'zad_users'             then 'id'
    when 'family_chores'         then 'family_id'
    when 'zad_purchase_ratings'  then 'user_id'
    when 'zad_household_traits'  then 'user_id'
    when 'zad_notification_sharing' then 'user_id'
    else null
  end;
  if v_owner_col is null then
    return jsonb_build_object('ok', false, 'error', 'table_not_undoable', 'table', v_act.target_table);
  end if;

  -- المخزن والقايمة للبيت (20261011160000): الصف بتاع اللي بيتراجع أو بتاع عيلته، زي RLS بتاعهم.
  -- مهام العيلة (E27c): عضو في عيلة الصف. المكتوب في agent_actions هو اللي اتسجل باسم المنادي، والعيلة بتتفحص هنا.
  v_scope := case
    when v_act.target_table = 'family_chores'
      then 't.family_id in (select m.family_id from public.family_members m where m.user_id = $2)'
    when v_act.target_table in ('zad_inventory', 'zad_shopping_list')
      then format('(t.%1$I = $2 or t.family_id in (select m.family_id from public.family_members m where m.user_id = $2))', v_owner_col)
    else format('t.%I = $2', v_owner_col)
  end;

  -- رد المستلم (قبول أو رفض) نهائي: مايتراجعش أبداً. التراجع للإسناد اللي لسه pending بس.
  if v_act.tool_name = 'family_chore_respond' then
    return jsonb_build_object('ok', false, 'error', 'chore_response_final');
  end if;

  -- إسناد مهمة (E27c): مايتراجعش بعد ما المستلم رد أو المهمة خلصت، عشان الإسناد مايتمسحش من تحت إيده.
  -- الإسناد لنفسك (accepted من أول لحظة) بيتراجع طول ما المهمة ماخلصتش.
  if v_act.target_table = 'family_chores' and v_act.tool_name = 'family_chore_assign' then
    declare
      v_chore public.family_chores%rowtype;
      v_self boolean := (v_act.new_state ->> 'assigned_to') is not distinct from (v_act.new_state ->> 'assigned_by');
    begin
      select * into v_chore from public.family_chores where id = v_act.target_id;
      if found then
        if v_chore.is_completed then
          return jsonb_build_object('ok', false, 'error', 'chore_completed');
        end if;
        if not v_self and (v_chore.response_status <> 'pending' or v_chore.responded_at is not null) then
          return jsonb_build_object('ok', false, 'error', 'chore_already_answered');
        end if;
      end if;
    end;
  end if;

  select count(*) into v_newer from public.agent_actions
   where user_id = v_uid
     and target_table = v_act.target_table
     and target_id = v_act.target_id
     and status = 'applied'
     and seq > v_act.seq;
  if v_newer > 0 then
    return jsonb_build_object('ok', false, 'error', 'newer_action_exists', 'newer_count', v_newer);
  end if;

  -- أعمدة الرد على المهمة بتتغير من الـRPCs وهنا بس (zad_family_chores_response_guard).
  if v_act.target_table = 'family_chores' then
    perform set_config('zad.chore_response', 'on', true);
    perform set_config('zad.family_ledger', 'on', true);
  end if;

  -- E28 بند ٦: إنهاء سمة بيتراجع بفتحها تاني، إلا لو اتفتحت سمة بنفس الاسم لنفس الفرد في الوقت ده.
  if v_act.target_table = 'zad_household_traits' and v_act.previous_state is not null
     and (v_act.previous_state ->> 'ends_on') is null and (v_act.new_state ->> 'ends_on') is not null then
    if exists (select 1 from public.zad_household_traits h
                where h.member_id = (v_act.previous_state ->> 'member_id')::uuid and h.trait = v_act.previous_state ->> 'trait'
                  and h.ends_on is null and h.id <> v_act.target_id) then
      return jsonb_build_object('ok', false, 'error', 'trait_reopened');
    end if;
  end if;

  if v_act.previous_state is null then
    if v_act.target_table = 'zad_users' then
      return jsonb_build_object('ok', false, 'error', 'profile_delete_refused');
    end if;
    execute format('delete from public.%I t where t.id = $1 and ', v_act.target_table) || v_scope
      using v_act.target_id, v_uid;
    get diagnostics v_rows = row_count;

  else
    if v_act.new_state is null
       and (v_act.previous_state ->> v_owner_col)::uuid is distinct from v_uid
       and not (v_act.target_table in ('zad_inventory', 'zad_shopping_list')
                and (v_act.previous_state ->> 'family_id')::uuid in
                    (select m.family_id from public.family_members m where m.user_id = v_uid))
       and not (v_act.target_table = 'family_chores'
                and (v_act.previous_state ->> 'family_id')::uuid in
                    (select m.family_id from public.family_members m where m.user_id = v_uid)) then
      return jsonb_build_object('ok', false, 'error', 'ownership_mismatch');
    end if;

    execute format('select exists (select 1 from public.%I where id = $1)', v_act.target_table)
      into v_exists using v_act.target_id;

    if v_act.new_state is null and not v_exists then
      -- حذف حقيقي: الصف بيرجع بنفس الـid.
      begin
        execute format(
          'insert into public.%I select * from jsonb_populate_record(null::public.%I, $1)',
          v_act.target_table, v_act.target_table
        ) using v_act.previous_state;
        get diagnostics v_rows = row_count;
      exception when unique_violation then
        return jsonb_build_object('ok', false, 'error', 'row_exists', 'table', v_act.target_table);
      end;
      -- صف السلة بتاع الحذف ده اتقفل، عشان «رجّع اللي اتمسح» مايرجعوش تاني.
      update public.zad_trash set restored_at = now()
       where table_name = v_act.target_table and row_id = v_act.target_id and user_id = v_uid and restored_at is null;
    else
      -- تعديل، أو «حذف» ناعم والصف لسه موجود (delete_obligation = active false): الأعمدة اللي اتغيرت بترجع.
      select string_agg(format('%I = r.%I', k, k), ', ')
        into v_set
        from jsonb_object_keys(v_act.previous_state) k
       where k <> 'id' and k <> v_owner_col;

      if v_set is null then
        return jsonb_build_object('ok', false, 'error', 'nothing_to_restore');
      end if;

      execute format(
        'update public.%I t set %s from (select * from jsonb_populate_record(null::public.%I, $3)) r
          where t.id = $1 and ' || v_scope, v_act.target_table, v_set, v_act.target_table
      ) using v_act.target_id, v_uid, v_act.previous_state;
      get diagnostics v_rows = row_count;
    end if;
  end if;

  if v_act.target_table = 'family_chores' then
    perform set_config('zad.chore_response', '', true);
    perform set_config('zad.family_ledger', '', true);
  end if;

  -- E27c+: إنجاز مهمة دوا (medicine_task_done) بيتراجع بالدوا كمان: الكمية اللي اتضافت بترجع، وصف التوريد (id = id المهمة) بيتمسح.
  if v_act.tool_name = 'medicine_task_done' and v_rows > 0 then
    perform public.zad_medicine_task_take_back(v_act.target_id, v_act.input);
  end if;

  if v_rows = 0 then
    return jsonb_build_object('ok', false, 'error', 'target_row_missing', 'table', v_act.target_table);
  end if;

  update public.agent_actions
     set status = 'undone', undone_at = now()
   where id = v_act.id;

  -- The round that produced this action is now a reverted round (null trace = no-op). Never fails the undo.
  begin
    perform public.zad_round_mark(v_act.trace_id, 'reverted');
  exception when others then
    null;
  end;

  return jsonb_build_object(
    'ok', true,
    'action_id', v_act.id,
    'tool_name', v_act.tool_name,
    'table', v_act.target_table,
    'rows', v_rows
  );
end;
$function$;
revoke all on function public.zad_agent_undo(uuid) from public, anon;
grant execute on function public.zad_agent_undo(uuid) to authenticated;

-- ── غلاف الموبايل: نسخة 20261201050000 + learned (القرارات البشرية بس؛ propose للسيرفر بس) ───────────────
create or replace function public.zad_commit_my_intent(
  p_kind text,
  p_client_event_id text,
  p_payload jsonb,
  p_occurred_at timestamptz default null,
  p_trace_id text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $w$
declare
  v_uid uuid := auth.uid();
  v_intent jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'reason', 'not_authenticated');
  end if;
  if p_kind is null or p_kind not in ('inventory.added', 'inventory.consumed', 'inventory.quantity_set',
                                      'inventory.rate_corrected',
                                      'money.logged', 'money.updated', 'money.deleted', 'money.limit_set',
                                      'money.category_budget_set', 'money.reclassified_cash_withdrawal',
                                      'settings.emergency_fund_set',
                                      'debt.added', 'debt.updated', 'debt.deleted',
                                      'obligation.added', 'obligation.updated', 'obligation.deleted',
                                      'subscription.added', 'subscription.updated', 'subscription.deleted',
                                      'settings.cycle_start_set', 'settings.market_set', 'settings.app_flag_set',
                                      'maintenance.added', 'maintenance.updated', 'maintenance.deleted',
                                      'document.saved', 'document.deleted',
                                      'appointment.added', 'appointment.updated', 'appointment.deleted',
                                      'family.chore_added', 'family.chore_pref_set', 'family.goal_added',
                                      'family.spend_limits_set', 'family.fund_added', 'family.fund_contributed',
                                      'family.challenge_added',
                                      'settings.notification_switch_set', 'settings.telegram_unlinked',
                                      'trait.set', 'trait.end',
                                      'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if p_occurred_at is not null and p_occurred_at > now() + interval '1 hour' then
    return jsonb_build_object('ok', false, 'reason', 'bad_shape');
  end if;

  v_intent := jsonb_build_object(
    'kind', p_kind,
    'client_event_id', p_client_event_id,
    'source', 'manual',
    'payload', p_payload);
  if p_occurred_at is not null then
    v_intent := v_intent || jsonb_build_object('occurred_at', p_occurred_at);
  end if;
  if nullif(btrim(coalesce(p_trace_id, '')), '') is not null then
    v_intent := v_intent || jsonb_build_object('trace_id', btrim(p_trace_id));
  end if;
  return public.zad_commit_intent(v_intent);
end;
$w$;

revoke all on function public.zad_commit_my_intent(text, text, jsonb, timestamptz, text) from public, anon;
grant execute on function public.zad_commit_my_intent(text, text, jsonb, timestamptz, text) to authenticated, service_role;
