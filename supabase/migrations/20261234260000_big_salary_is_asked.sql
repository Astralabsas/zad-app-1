-- A salary far above the customer's usual transfers was never asked about (owner report 31/12/2026: only small
-- transfers were on record, so the usual was their size and the real salary was thrown out as «too big»).
--   1. zad_salary_candidate: above 1.33 of the usual still asks when the deposit covers half of the last 30 days'
--      spending or more. Below 0.75 of the usual stays silent, as before.
--   2. zad_answer_salary_cycle: the same answer the Telegram buttons give, for the app. The person comes from auth.uid().
--   3. Deposits of the last two days that this rule missed are asked about once.
--   4. zad_family_money_view also gives «balance», the money in hand before the reserved bills, which the app now leads with.
-- Rollback: drop function public.zad_answer_salary_cycle(uuid, boolean); re-apply zad_salary_candidate from
--   20261025001500_salary_opens_cycle.sql and zad_family_money_view from 20261233210000_one_budget_number.sql.
create or replace function public.zad_salary_candidate(p_user uuid, p_txn uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public'
as $function$
declare
  v_t record;
  v_tz text;
  v_day int;
  v_pay int;
  v_cur text;
  v_usual numeric;
  v_spent numeric;
  v_pantry jsonb;
begin
  select t.id, t.amount, t.txn_kind, t.source_type, t.created_at, t.currency
    into v_t from public.zad_transactions t where t.id = p_txn and t.user_id = p_user;
  if v_t.id is null or v_t.txn_kind is distinct from 'income' or v_t.source_type is distinct from 'notification_listener'
     or coalesce(v_t.amount, 0) <= 0
     -- دخل قديم بيتسجّل متأخر (بتاريخه) مش «النهارده».
     or v_t.created_at < now() - interval '2 days' then
    return null;
  end if;
  select public.zad_market_timezone(u.country), u.cycle_start_day, coalesce(v_t.currency, u.currency)
    into v_tz, v_pay, v_cur from public.zad_users u where u.id = p_user;
  if v_tz is null then
    return null;
  end if;
  v_day := extract(day from v_t.created_at at time zone v_tz)::int;
  if v_pay = v_day then
    return null;
  end if;
  if exists (select 1 from public.zad_voice_moments m
              where m.user_id = p_user and m.moment = 'salary_cycle' and m.created_at > now() - interval '20 days') then
    return null;
  end if;

  select percentile_cont(0.5) within group (order by mx) into v_usual
    from (select max(t.amount) mx from public.zad_transactions t
           where t.user_id = p_user and t.txn_kind = 'income' and t.id <> p_txn
             and t.created_at > now() - interval '6 months'
           group by date_trunc('month', t.created_at at time zone v_tz)) m
   having count(*) >= 2;
  if v_t.amount < 0.75 * v_usual then
    return null;
  end if;
  if v_usual is null or v_t.amount > 1.33 * v_usual then
    select coalesce(sum(t.amount), 0) into v_spent from public.zad_transactions t
     where t.user_id = p_user and t.txn_kind = 'expense' and t.created_at > now() - interval '30 days';
    if v_spent <= 0 or v_t.amount < 0.5 * v_spent then
      return null;
    end if;
  end if;

  -- المخزن اللي يكفي أسبوع وأكتر بمعدل استهلاكه المتعلَّم — أكتر ٣.
  select coalesce(jsonb_agg(jsonb_build_object('name', p.item_name, 'days', p.days) order by p.days desc), '[]'::jsonb)
    into v_pantry
    from (select i.item_name, floor(i.quantity / c.avg_daily_qty)::int days
            from public.zad_inventory i
            join public.zad_consumption c on c.user_id = i.user_id and c.item_name = i.item_name
           where i.user_id = p_user and c.rate_known and c.avg_daily_qty > 0 and i.quantity > 0
             and i.quantity / c.avg_daily_qty >= 7
           order by i.quantity / c.avg_daily_qty desc
           limit 3) p;

  return jsonb_build_object(
    'txn_id', v_t.id, 'amount', v_t.amount, 'currency', v_cur, 'day', v_day,
    'pay_day', v_pay, 'usual', v_usual, 'pantry', v_pantry);
end;
$function$;

create or replace function public.zad_answer_salary_cycle(p_moment uuid, p_yes boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_yes is null then return jsonb_build_object('ok', false, 'reason', 'bad_payload'); end if;
  return public.zad_salary_cycle_service(auth.uid(), p_moment, p_yes);
end $$;
revoke all on function public.zad_answer_salary_cycle(uuid, boolean) from public, anon;
grant execute on function public.zad_answer_salary_cycle(uuid, boolean) to authenticated;

create or replace function public.zad_family_money_view()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_family uuid;
  v_rows jsonb;
  v_cur int;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select family_id into v_family from public.family_members
   where user_id = v_me and role = 'admin' limit 1;
  if v_family is null then raise exception 'not_family_admin' using errcode = '42501'; end if;

  select coalesce(jsonb_agg(r.j order by r.is_me desc, r.name), '[]'::jsonb) into v_rows
    from (
      select m.user_id = v_me as is_me, coalesce(nullif(btrim(m.alias), ''), '') as name,
             jsonb_build_object(
               'user_id', m.user_id, 'is_me', m.user_id = v_me,
               'name', coalesce(nullif(btrim(m.alias), ''), ''),
               'currency', s ->> 'currency',
               'limit', (s ->> 'monthly_limit')::numeric, 'spent', (s ->> 'spent')::numeric,
               'reserved', (s ->> 'committed')::numeric, 'available', (s ->> 'available')::numeric,
               'balance', (s ->> 'remaining')::numeric) as j
        from public.family_members m
        cross join lateral (select public.zad_budget_state(m.user_id) as s) b(s)
       where m.family_id = v_family and coalesce(m.role, 'member') <> 'child'
         and public.zad_family_share_granted(v_me, m.user_id, 'spending')
    ) r;

  select count(distinct e ->> 'currency') into v_cur from jsonb_array_elements(v_rows) e;
  return jsonb_build_object('members', v_rows, 'mixed_currency', v_cur > 1,
    'totals', case when v_cur = 1 then (
      select jsonb_build_object('currency', min(e ->> 'currency'),
        'limit', sum((e ->> 'limit')::numeric), 'spent', sum((e ->> 'spent')::numeric),
        'reserved', sum((e ->> 'reserved')::numeric), 'available', sum((e ->> 'available')::numeric),
        'balance', sum((e ->> 'balance')::numeric))
        from jsonb_array_elements(v_rows) e) end);
end $$;

do $$
declare
  r record;
  v_facts jsonb;
begin
  for r in
    select t.id, t.user_id from public.zad_transactions t
     where t.txn_kind = 'income' and t.source_type = 'notification_listener' and t.created_at > now() - interval '2 days'
     order by t.amount desc
  loop
    v_facts := public.zad_salary_candidate(r.user_id, r.id);
    if v_facts is not null then
      insert into public.zad_voice_moments (user_id, moment, facts, dedupe_key)
      values (r.user_id, 'salary_cycle', v_facts, 'salary_cycle:' || r.id)
      on conflict (user_id, dedupe_key) do nothing;
    end if;
  end loop;
end $$;
