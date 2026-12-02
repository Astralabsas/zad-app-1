-- E26a: سمات بيت جديدة (newlywed، student_abroad، single_parent)، والتطبيق يقدر يسجّل السمات من الباب.
--   1. CHECK الجدول و zad_intent_trait (نسخة 20261128120000 بالظبط، القايمة بس اتوسّعت).
--   2. غلاف الموبايل (نسخة 20261130100000) + trait.set و trait.end. المستخدم من الـJWT، والباب بيرفض فرد من بيت تاني.

alter table public.zad_household_traits drop constraint if exists zad_household_traits_trait_check;
alter table public.zad_household_traits add constraint zad_household_traits_trait_check
  check (trait in ('breadwinner', 'elder', 'alone', 'has_minor', 'travelling', 'newlywed', 'student_abroad', 'single_parent'));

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
      return jsonb_build_object('ok', false, 'reason', 'trait_already_open');
    end if;
    insert into public.zad_household_traits (user_id, member_id, trait, starts_on, source)
    values (p_uid, v_member, v_trait, coalesce(v_starts, current_date), v_source)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null::jsonb,
      'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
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
  end if;

  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

revoke all on function public.zad_intent_trait(uuid, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- غلاف الموبايل: نفس قايمة 20261130100000 + trait.set و trait.end.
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
                                      'trait.set', 'trait.end') then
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
