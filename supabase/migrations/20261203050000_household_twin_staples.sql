-- E33-1: التوأم الرقمي للبيت، شريحة رفيعة بسمة واحدة: «صنف أساسي» (بتشتريه كل N يوم).
--   * العامل الليلي (update-behavior-profile/staples.ts، بقواعد) بيكتب بـzad_twin_write_staples (service_role بس).
--   * كل سمة ليها دليل (evidence_count, window_days, آخر شرا) وثقة وتاريخ، وبتضعف وقت القراية (zad_twin_weight).
--   * «صح»/«غلط» من الباب: trait.verdict. «غلط» أقوى من أي استنتاج: الصف مابيتكتبش ولا بيتمسح بعدها.
--   * القياس: select * from zad_twin_verdict_counts;
--   * zad_intent_trait = نسخة 20261202120000 + فرع trait.verdict. zad_commit_my_intent = نسخة 20261203040000 + النوع الجديد.
-- member_id فاضي = سمة بيت (مفيش لسه كاتب لسمات الأفراد: ملاحظات الشرا مش مربوطة بفرد).

create table if not exists public.zad_household_twin (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  member_id uuid references public.zad_household_members(id) on delete cascade,
  trait text not null check (trait in ('staple')),
  key text not null check (char_length(key) between 1 and 200),
  value jsonb not null,
  evidence_count integer not null check (evidence_count > 0),
  window_days integer not null check (window_days > 0),
  confidence numeric not null check (confidence between 0 and 1),
  computed_at timestamptz not null default now(),
  user_override jsonb,
  unique nulls not distinct (user_id, member_id, trait, key)
);
alter table public.zad_household_twin enable row level security;
drop policy if exists household_twin_read_own on public.zad_household_twin;
create policy household_twin_read_own on public.zad_household_twin
  for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.zad_household_twin from anon, authenticated;
grant select on public.zad_household_twin to authenticated, service_role;

-- الذبول: كاملة طول دورة من آخر شرا، وبعدها نصها كل دورة تأخير.
create or replace function public.zad_twin_weight(p_confidence numeric, p_last date, p_cycle integer, p_as_of date default current_date)
returns numeric
language sql
immutable
set search_path = public
as $fn$
  select round(p_confidence * power(0.5::numeric,
    greatest(0, (p_as_of - p_last) - p_cycle)::numeric / greatest(p_cycle, 1)), 4)
$fn$;

-- اللي يتعرض ويتقترح: مش باهت (ربع أو أكتر) ومش متقال عليه «غلط». RLS بتاع الجدول (security_invoker).
create or replace view public.zad_my_staples with (security_invoker = true) as
select t.id, t.user_id, t.key, t.value ->> 'item' as item, (t.value ->> 'cycle_days')::integer as cycle_days,
       t.evidence_count, t.window_days, (t.value ->> 'last_bought')::date as last_bought,
       round(w.weight * 100)::integer as confidence_pct, t.user_override ->> 'verdict' as verdict, t.computed_at
  from public.zad_household_twin t
  cross join lateral (select public.zad_twin_weight(t.confidence, (t.value ->> 'last_bought')::date,
                                                    (t.value ->> 'cycle_days')::integer) as weight) w
 where t.trait = 'staple' and t.member_id is null and w.weight >= 0.25
   and (t.user_override ->> 'verdict') is distinct from 'wrong';
revoke all on public.zad_my_staples from anon, authenticated;
grant select on public.zad_my_staples to authenticated, service_role;

create or replace view public.zad_twin_verdict_counts with (security_invoker = true) as
select trait,
       count(*) filter (where user_override ->> 'verdict' = 'right') as right_count,
       count(*) filter (where user_override ->> 'verdict' = 'wrong') as wrong_count
  from public.zad_household_twin
 group by trait;
revoke all on public.zad_twin_verdict_counts from anon, authenticated;
grant select on public.zad_twin_verdict_counts to service_role;

-- كاتب العامل: p_rows هي كل سمات البيت دلوقتي. اللي دليله راح بيتمسح، إلا اللي العميل قال فيه رأيه.
create or replace function public.zad_twin_write_staples(p_user uuid, p_rows jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_rows jsonb := p_rows;
begin
  if p_user is null or v_rows is null or jsonb_typeof(v_rows) <> 'array' then
    raise exception 'bad_rows';
  end if;
  if public.zad_is_minor_user(p_user) then
    v_rows := '[]'::jsonb;
  end if;
  delete from public.zad_household_twin t
   where t.user_id = p_user and t.member_id is null and t.trait = 'staple' and t.user_override is null
     and not exists (select 1 from jsonb_array_elements(v_rows) r where r ->> 'key' = t.key);
  insert into public.zad_household_twin as t (user_id, trait, key, value, evidence_count, window_days, confidence)
  select p_user, 'staple', r ->> 'key', r -> 'value', (r ->> 'evidence_count')::integer, (r ->> 'window_days')::integer,
         (r ->> 'confidence')::numeric
    from jsonb_array_elements(v_rows) r
  on conflict (user_id, member_id, trait, key) do update
    set value = excluded.value, evidence_count = excluded.evidence_count, window_days = excluded.window_days,
        confidence = excluded.confidence, computed_at = now()
  where (t.user_override ->> 'verdict') is distinct from 'wrong';
end;
$fn$;
revoke all on function public.zad_twin_write_staples(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.zad_twin_write_staples(uuid, jsonb) to service_role;

-- رأي العميل (من الباب بس).
create or replace function public.zad_twin_apply_verdict(p_uid uuid, p_payload jsonb)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_verdict text := p_payload ->> 'verdict';
  v_id uuid;
  v_row public.zad_household_twin%rowtype;
begin
  if v_verdict is null or v_verdict not in ('right', 'wrong') then
    return jsonb_build_object('ok', false, 'reason', 'bad_verdict');
  end if;
  begin
    v_id := (p_payload ->> 'twin_id')::uuid;
  exception when others then
    v_id := null;
  end;
  select * into v_row from public.zad_household_twin where id = v_id and user_id = p_uid for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'twin_not_found');
  end if;
  if v_row.user_override ->> 'verdict' = 'wrong' and v_verdict = 'right' then
    return jsonb_build_object('ok', false, 'reason', 'twin_marked_wrong');
  end if;
  if (v_row.user_override ->> 'verdict') is distinct from v_verdict then
    update public.zad_household_twin
       set user_override = jsonb_build_object('verdict', v_verdict, 'at', now(), 'confidence', confidence)
     where id = v_row.id;
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row.id, 'payload', p_payload || jsonb_build_object(
    'row_id', v_row.id, 'trait', v_row.trait, 'key', v_row.key, 'before', v_row.user_override,
    'after', (select user_override from public.zad_household_twin where id = v_row.id)));
end;
$fn$;
revoke all on function public.zad_twin_apply_verdict(uuid, jsonb) from public, anon, authenticated, service_role;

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
  if p_kind = 'trait.verdict' then
    return public.zad_twin_apply_verdict(p_uid, p_payload);
  end if;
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

revoke all on function public.zad_intent_trait(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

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
                                      'appointment.added', 'appointment.updated', 'appointment.deleted', 'appointment.occurrence_confirmed',
                                      'family.chore_added', 'family.chore_pref_set', 'family.goal_added',
                                      'family.spend_limits_set', 'family.fund_added', 'family.fund_contributed',
                                      'family.challenge_added',
                                      'settings.notification_switch_set', 'settings.telegram_unlinked',
                                      'trait.set', 'trait.end', 'trait.verdict',
                                      'learned.confirm', 'learned.reject', 'learned.forget', 'learned.share_set',
                                      'purchase.received', 'purchase.rated',
                                      'family.link_invited', 'family.link_accepted', 'family.link_revoked') then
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
