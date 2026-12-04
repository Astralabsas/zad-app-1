-- E33 7.9: أكلات كل فرد بيحبها ومابيحبهاش، باللي قاله أو دخّله. من غير قاعدة تغذية، ومن غير نصيحة طبية، ومن غير منع أكل.
--
-- الخصوصية (نفس أفراد 20261205200000، zad_trait_scope):
--   * الفرد بيشوف ويكتب ذوقه. البالغ اللي ليه حساب: محدش غيره يشوف ذوقه ولا يكتبه.
--   * القاصر والفرد من غير حساب: صاحب الحساب (أدمن بالغ) بيشوف ويكتب. القاصر نفسه بيشوف بس.
--   * الشيف والمنيو بياخدوا قايمة البيت المجمّعة من غير أسماء (zad_household_tastes، service_role بس).
-- الكتابة من الباب: trait.taste_set / trait.taste_remove. zad_intent_trait = نسخة 20261203050000 + الفرع،
-- وzad_commit_my_intent = نسخة 20261206400000 + النوعين. Idempotent.

create table if not exists public.zad_member_tastes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade, -- اللي كتبها
  subject_user_id uuid references auth.users(id) on delete cascade, -- عن مين (null: فرد من غير حساب)
  subject_member_id uuid references public.family_members(id) on delete cascade,
  item text not null check (char_length(btrim(item)) between 2 and 60),
  liked boolean not null,
  source text not null check (source in ('manual', 'said')),
  updated_at timestamptz not null default now(),
  check (subject_user_id is not null or subject_member_id is not null)
);
create unique index if not exists zad_member_tastes_one_idx on public.zad_member_tastes
  (coalesce(subject_user_id, subject_member_id), lower(item));
create index if not exists zad_member_tastes_user_idx on public.zad_member_tastes (user_id);
create index if not exists zad_member_tastes_member_idx on public.zad_member_tastes (subject_member_id);
alter table public.zad_member_tastes enable row level security;
revoke all on public.zad_member_tastes from anon, authenticated;
grant select on public.zad_member_tastes to service_role;

-- مين المنادي بالنسبة لذوق الفرد. null = مالوش دعوة (ومنه الأدمن على بالغ ليه حساب).
create or replace function public.zad_taste_scope(p_member uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_scope jsonb := public.zad_trait_scope(p_member);
begin
  if v_scope is null then return null; end if;
  if not (v_scope ->> 'is_me')::boolean and not (v_scope ->> 'minor')::boolean and (v_scope ->> 'subject') is not null then
    return null;
  end if;
  return v_scope || jsonb_build_object('can_add', not ((v_scope ->> 'is_me')::boolean and (v_scope ->> 'minor')::boolean));
end;
$$;
revoke all on function public.zad_taste_scope(uuid) from public, anon, authenticated, service_role;

create or replace function public.zad_intent_taste(p_uid uuid, p_kind text, p_payload jsonb)
returns jsonb language plpgsql set search_path = public as $fn$
declare
  v_member uuid;
  v_subject uuid;
  v_scope jsonb;
  v_item text := regexp_replace(btrim(coalesce(p_payload ->> 'item', '')), '\s+', ' ', 'g');
  v_id uuid;
begin
  if p_kind = 'trait.taste_remove' then
    begin v_id := (p_payload ->> 'taste_id')::uuid; exception when others then v_id := null; end;
    delete from public.zad_member_tastes t
     where t.id = v_id and not public.zad_trait_minor(p_uid, null)
       and (t.subject_user_id = p_uid
            -- اللي أنا كتبته عن قاصر أو فرد من غير حساب.
            or (t.user_id = p_uid and (t.subject_user_id is null or public.zad_trait_minor(t.subject_user_id, t.subject_member_id))));
    if not found then return jsonb_build_object('ok', false, 'reason', 'taste_not_found'); end if;
    return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', p_payload);
  end if;

  if char_length(v_item) not between 2 and 60 or jsonb_typeof(p_payload -> 'liked') is distinct from 'boolean' then
    return jsonb_build_object('ok', false, 'reason', 'bad_taste');
  end if;
  if nullif(p_payload ->> 'family_member_id', '') is null then
    -- «أنا» (من التطبيق أو من كلامه في الشات): من غير JWT كمان.
    if public.zad_trait_minor(p_uid, null) then return jsonb_build_object('ok', false, 'reason', 'not_allowed'); end if;
    v_subject := p_uid;
    select id into v_member from public.family_members where user_id = p_uid order by created_at, id limit 1;
  else
    -- على فرد تاني: من التطبيق بس (JWT صاحب الطلب).
    if auth.uid() is distinct from p_uid then return jsonb_build_object('ok', false, 'reason', 'not_allowed'); end if;
    begin v_member := (p_payload ->> 'family_member_id')::uuid; exception when others then v_member := null; end;
    if v_member is not null then v_scope := public.zad_taste_scope(v_member); end if;
    if v_scope is null or not (v_scope ->> 'can_add')::boolean then
      return jsonb_build_object('ok', false, 'reason', 'not_allowed');
    end if;
    v_subject := (v_scope ->> 'subject')::uuid;
  end if;
  if (select count(*) from public.zad_member_tastes
       where coalesce(subject_user_id, subject_member_id) = coalesce(v_subject, v_member)) >= 100 then
    return jsonb_build_object('ok', false, 'reason', 'too_many');
  end if;
  insert into public.zad_member_tastes (user_id, subject_user_id, subject_member_id, item, liked, source)
  values (p_uid, v_subject, v_member, v_item, (p_payload ->> 'liked')::boolean,
          case when p_payload ->> 'source' = 'said' then 'said' else 'manual' end)
  on conflict (coalesce(subject_user_id, subject_member_id), lower(item)) do update
    set liked = excluded.liked, source = excluded.source, user_id = excluded.user_id, updated_at = now()
  returning id into v_id;
  return jsonb_build_object('ok', true, 'row_id', v_id, 'payload', p_payload || jsonb_build_object('row_id', v_id));
end;
$fn$;
revoke all on function public.zad_intent_taste(uuid, text, jsonb) from public, anon, authenticated, service_role;

create or replace function public.zad_member_tastes(p_member uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_scope jsonb := public.zad_taste_scope(p_member);
  v_subject uuid;
  v_member uuid;
begin
  if v_scope is null then return jsonb_build_object('ok', false, 'reason', 'not_allowed'); end if;
  v_subject := (v_scope ->> 'subject')::uuid;
  v_member := (v_scope ->> 'member')::uuid;
  return jsonb_build_object('ok', true, 'can_add', v_scope -> 'can_add', 'tastes', (
    select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'item', t.item, 'liked', t.liked,
             'can_delete', (v_scope ->> 'can_add')::boolean) order by t.liked desc, t.updated_at desc), '[]'::jsonb)
      from public.zad_member_tastes t
     -- اللي اتكتب على العضوية قبل ما يبقى ليه حساب بيفضل بتاعه.
     where t.subject_user_id = v_subject or (t.subject_user_id is null and t.subject_member_id = v_member)));
end;
$$;
revoke all on function public.zad_member_tastes(uuid) from public, anon;
grant execute on function public.zad_member_tastes(uuid) to authenticated;

-- قايمة البيت للشيف والمنيو: من غير أسماء ولا مين.
create or replace function public.zad_household_tastes(p_user uuid)
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  with home as (
    select f.id, f.user_id from public.family_members f
     where f.family_id in (select x.family_id from public.family_members x where x.user_id = p_user)
  ), mine as (
    select lower(t.item) as k, max(t.item) as item, t.liked, max(t.updated_at) as at
      from public.zad_member_tastes t
     where t.subject_user_id = p_user
        or t.subject_user_id in (select h.user_id from home h)
        or (t.subject_user_id is null and t.subject_member_id in (select h.id from home h))
     group by lower(t.item), t.liked
  )
  select jsonb_build_object(
    'likes', coalesce((select jsonb_agg(item) from (select item from mine where liked order by at desc, item limit 20) a), '[]'::jsonb),
    'dislikes', coalesce((select jsonb_agg(item) from (select item from mine where not liked order by at desc, item limit 20) b), '[]'::jsonb));
$$;
revoke all on function public.zad_household_tastes(uuid) from public, anon, authenticated;
grant execute on function public.zad_household_tastes(uuid) to service_role;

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
  if p_kind in ('trait.taste_set', 'trait.taste_remove') then
    return public.zad_intent_taste(p_uid, p_kind, p_payload);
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
                                      'family.link_invited', 'family.link_accepted', 'family.link_revoked',
                                      'family.custody_proposed', 'family.custody_confirmed', 'family.custody_declined',
                                      'family.custody_stopped',
                                      'family.custody_delegated', 'family.custody_delegation_accepted',
                                      'family.custody_delegation_declined', 'family.custody_delegation_stopped',
                                      'trait.taste_set', 'trait.taste_remove') then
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
