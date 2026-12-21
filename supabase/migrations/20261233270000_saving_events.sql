-- م١.٦ «وفّرلك»: رقم التوفير الحقيقي بس.
--
-- zad_saving_events صف لكل توفير اتحقق فعلاً (اشتراك اتلغى فعلاً بسعره الحقيقي)، مش تقدير ولا «ممكن توفر».
-- التقديرات ماتدخلش هنا أبداً: الكارت في الصفحة الرئيسية بيتخفي لما المجموع صفر.
-- العميل يقرا صفوفه بس. الكتابة من دوال security definer جوه الباب، مفيش insert/update/delete للعميل.
create table if not exists public.zad_saving_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('cheaper_price', 'avoided_waste', 'cancelled_sub', 'avoided_duplicate')),
  amount numeric not null check (amount > 0),
  currency text not null,
  source_ref text not null,
  created_at timestamptz default now(),
  unique (user_id, kind, source_ref)
);
alter table public.zad_saving_events enable row level security;
drop policy if exists saving_events_select_own on public.zad_saving_events;
create policy saving_events_select_own on public.zad_saving_events for select to authenticated using (user_id = auth.uid());
revoke all on public.zad_saving_events from public, anon, authenticated;
grant select on public.zad_saving_events to authenticated;

-- zad_intent_subscription: body of 20261231992000_money_fils_precision.sql, only the saving insert added.
-- اشتراك شغّال اتقفل (is_active true -> false) = توفير بسعره الحقيقي. مرة واحدة لكل اشتراك (source_ref = id الاشتراك).
create or replace function public.zad_intent_subscription(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_patch jsonb;
  v_row public.zad_subscriptions%rowtype;
  v_key text;
  v_title text;
  v_amount numeric;
  v_cycle text;
  v_date text;
  v_row_id uuid;
  v_new_id uuid;
  v_day int;
  v_type text;
begin
  if p_kind not in ('subscription.added', 'subscription.updated', 'subscription.deleted') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;

  if p_kind in ('subscription.updated', 'subscription.deleted') then
    begin
      select * into v_row from public.zad_subscriptions
       where id = (v_payload ->> 'item_id')::uuid and user_id = p_uid for update;
    exception when others then
      v_row := null;
    end;
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'item_not_found');
    end if;
  end if;

  if p_kind = 'subscription.added' then
    if nullif(v_payload ->> 'item_id', '') is not null then
      begin
        v_new_id := (v_payload ->> 'item_id')::uuid;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'item_not_found');
      end;
      select * into v_row from public.zad_subscriptions where id = v_new_id;
      if v_row.id is not null then
        if v_row.user_id <> p_uid then
          return jsonb_build_object('ok', false, 'reason', 'item_not_found');
        end if;
        return jsonb_build_object('ok', true, 'row_id', v_row.id,
          'payload', v_payload || jsonb_build_object('row_id', v_row.id, 'after', to_jsonb(v_row), 'replayed', true));
      end if;
    end if;
    v_title := btrim(coalesce(v_payload ->> 'title', ''));
    if length(v_title) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'subscription_title_invalid');
    end if;
    begin
      v_amount := public.zad_round_money(p_uid, (v_payload ->> 'amount')::numeric);
    exception when others then
      v_amount := null;
    end;
    if v_amount is null or v_amount <= 0 then
      return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
    elsif v_amount > 100000000 then
      return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
    end if;
    v_date := nullif(v_payload ->> 'renewal_date', '');
    if v_date is not null then
      begin
        if v_date !~ '^\d{4}-\d{2}-\d{2}' then raise exception 'bad'; end if;
        v_date := substring(v_date from 1 for 10);
        perform v_date::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'renewal_date_invalid');
      end;
    end if;
    v_cycle := coalesce(nullif(v_payload ->> 'billing_cycle', ''), 'MONTHLY');
    if v_cycle not in ('MONTHLY', 'YEARLY', 'WEEKLY') then
      return jsonb_build_object('ok', false, 'reason', 'billing_cycle_invalid');
    end if;
    if nullif(v_payload ->> 'due_day', '') is not null then
      begin
        v_day := (v_payload ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    v_type := coalesce(nullif(v_payload ->> 'type', ''), 'subscription');
    if v_type !~ '^[a-z_]{2,30}$' then
      return jsonb_build_object('ok', false, 'reason', 'subscription_type_invalid');
    end if;
    insert into public.zad_subscriptions (id, user_id, title, amount, renewal_date, category, billing_cycle, is_active, due_day,
                                          type, provider, auto_deduct)
    values (coalesce(v_new_id, gen_random_uuid()), p_uid, v_title, v_amount, v_date,
            nullif(btrim(coalesce(v_payload ->> 'category', '')), ''), v_cycle, true, v_day, v_type,
            nullif(btrim(coalesce(v_payload ->> 'provider', '')), ''),
            coalesce((v_payload ->> 'auto_deduct')::boolean, false))
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null,
      'after', (select to_jsonb(s) from public.zad_subscriptions s where s.id = v_row_id));
  elsif p_kind = 'subscription.updated' then
    v_patch := v_payload -> 'patch';
    if v_patch is null or jsonb_typeof(v_patch) <> 'object' or v_patch = '{}'::jsonb then
      return jsonb_build_object('ok', false, 'reason', 'patch_empty');
    end if;
    for v_key in select jsonb_object_keys(v_patch) loop
      if v_key not in ('title', 'amount', 'renewal_date', 'due_day', 'is_active', 'category', 'billing_cycle', 'type',
                       'provider', 'auto_deduct') then
        return jsonb_build_object('ok', false, 'reason', 'patch_field_unknown');
      end if;
    end loop;
    if v_patch ? 'title' and length(btrim(coalesce(v_patch ->> 'title', ''))) not between 2 and 120 then
      return jsonb_build_object('ok', false, 'reason', 'subscription_title_invalid');
    end if;
    if v_patch ? 'amount' then
      begin
        v_amount := public.zad_round_money(p_uid, (v_patch ->> 'amount')::numeric);
      exception when others then
        v_amount := null;
      end;
      if v_amount is null or v_amount <= 0 then
        return jsonb_build_object('ok', false, 'reason', 'amount_not_positive');
      elsif v_amount > 100000000 then
        return jsonb_build_object('ok', false, 'reason', 'amount_over_cap');
      end if;
    end if;
    if v_patch ? 'renewal_date' and nullif(v_patch ->> 'renewal_date', '') is not null then
      begin
        if v_patch ->> 'renewal_date' !~ '^\d{4}-\d{2}-\d{2}' then raise exception 'bad'; end if;
        perform substring(v_patch ->> 'renewal_date' from 1 for 10)::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'renewal_date_invalid');
      end;
    end if;
    if v_patch ? 'due_day' and nullif(v_patch ->> 'due_day', '') is not null then
      begin
        v_day := (v_patch ->> 'due_day')::int;
      exception when others then
        v_day := null;
      end;
      if v_day is null or v_day not between 1 and 31 then
        return jsonb_build_object('ok', false, 'reason', 'due_day_invalid');
      end if;
    end if;
    if v_patch ? 'billing_cycle' and coalesce(v_patch ->> 'billing_cycle', '') not in ('MONTHLY', 'YEARLY', 'WEEKLY') then
      return jsonb_build_object('ok', false, 'reason', 'billing_cycle_invalid');
    end if;
    if v_patch ? 'type' and coalesce(v_patch ->> 'type', '') !~ '^[a-z_]{2,30}$' then
      return jsonb_build_object('ok', false, 'reason', 'subscription_type_invalid');
    end if;
    if v_patch ? 'is_active' and jsonb_typeof(v_patch -> 'is_active') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'is_active_invalid');
    end if;
    if v_patch ? 'auto_deduct' and jsonb_typeof(v_patch -> 'auto_deduct') <> 'boolean' then
      return jsonb_build_object('ok', false, 'reason', 'auto_deduct_invalid');
    end if;
    update public.zad_subscriptions
       set title = case when v_patch ? 'title' then btrim(v_patch ->> 'title') else title end,
           amount = case when v_patch ? 'amount' then v_amount else amount end,
           renewal_date = case when v_patch ? 'renewal_date' then substring(nullif(v_patch ->> 'renewal_date', '') from 1 for 10) else renewal_date end,
           due_day = case when v_patch ? 'due_day' then nullif(v_patch ->> 'due_day', '')::int else due_day end,
           category = case when v_patch ? 'category' then nullif(btrim(coalesce(v_patch ->> 'category', '')), '') else category end,
           billing_cycle = case when v_patch ? 'billing_cycle' then v_patch ->> 'billing_cycle' else billing_cycle end,
           type = case when v_patch ? 'type' then v_patch ->> 'type' else type end,
           provider = case when v_patch ? 'provider' then nullif(btrim(coalesce(v_patch ->> 'provider', '')), '') else provider end,
           auto_deduct = case when v_patch ? 'auto_deduct' then (v_patch ->> 'auto_deduct')::boolean else auto_deduct end,
           is_active = case when v_patch ? 'is_active' then (v_patch ->> 'is_active')::boolean else is_active end
     where id = v_row.id;
    if v_row.is_active and v_patch ? 'is_active' and (v_patch ->> 'is_active')::boolean is false and v_row.amount > 0 then
      insert into public.zad_saving_events (user_id, kind, amount, currency, source_ref)
      select p_uid, 'cancelled_sub', v_row.amount, u.currency, v_row.id::text
        from public.zad_users u where u.id = p_uid and u.currency is not null
      on conflict do nothing;
    end if;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(s) from public.zad_subscriptions s where s.id = v_row_id));
  else
    delete from public.zad_subscriptions where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row), 'after', null);
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;
