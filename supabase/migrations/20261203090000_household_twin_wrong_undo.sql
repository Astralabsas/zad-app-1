-- E33-1، قرار المالك ٢٠٢٦-١٢-٠٣: «غلط» مش نهائية، ضغطة بالغلط لازم تترجع (بيعدّل على 20261203050000).
--   * «غلط» = كتم ٣٠ يوم: السمة متستخبية ومابتتقترحش ومابتتمسحش. العامل بيحدّث أرقامها عادي.
--   * بعد المدة بتظهر تاني لو استنتاج جديد (computed_at بعد نهاية الكتم) لسه شايفها.
--   * trait.verdict = 'clear' بيشيل «غلط» (Undo و«رجّعها»). المكتومة في zad_my_muted_staples.
--   * القياس: wrong_times على الصف. انتهاء المدة مابيمسحش «غلط» من العد، التراجع بس هو اللي بيشيلها.

alter table public.zad_household_twin
  add column if not exists wrong_times integer not null default 0 check (wrong_times >= 0);
update public.zad_household_twin set wrong_times = 1 where user_override ->> 'verdict' = 'wrong' and wrong_times = 0;

create or replace function public.zad_twin_muted_until(p_override jsonb)
returns timestamptz
language sql
stable
set search_path = public
as $fn$
  select case when p_override ->> 'verdict' = 'wrong' then (p_override ->> 'at')::timestamptz + interval '30 days' end
$fn$;

create or replace view public.zad_my_staples with (security_invoker = true) as
select t.id, t.user_id, t.key, t.value ->> 'item' as item, (t.value ->> 'cycle_days')::integer as cycle_days,
       t.evidence_count, t.window_days, (t.value ->> 'last_bought')::date as last_bought,
       round(w.weight * 100)::integer as confidence_pct, nullif(t.user_override ->> 'verdict', 'wrong') as verdict,
       t.computed_at
  from public.zad_household_twin t
  cross join lateral (select public.zad_twin_weight(t.confidence, (t.value ->> 'last_bought')::date,
                                                    (t.value ->> 'cycle_days')::integer) as weight) w
  cross join lateral (select public.zad_twin_muted_until(t.user_override) as until) m
 where t.trait = 'staple' and t.member_id is null and w.weight >= 0.25
   and (m.until is null or (m.until <= now() and t.computed_at >= m.until));
revoke all on public.zad_my_staples from anon, authenticated;
grant select on public.zad_my_staples to authenticated, service_role;

create or replace view public.zad_my_muted_staples with (security_invoker = true) as
select t.id, t.user_id, t.value ->> 'item' as item, public.zad_twin_muted_until(t.user_override) as muted_until
  from public.zad_household_twin t
 where t.trait = 'staple' and t.member_id is null and public.zad_twin_muted_until(t.user_override) > now();
revoke all on public.zad_my_muted_staples from anon, authenticated;
grant select on public.zad_my_muted_staples to authenticated, service_role;

create or replace view public.zad_twin_verdict_counts with (security_invoker = true) as
select trait,
       count(*) filter (where user_override ->> 'verdict' = 'right') as right_count,
       coalesce(sum(wrong_times), 0)::bigint as wrong_count
  from public.zad_household_twin
 group by trait;
revoke all on public.zad_twin_verdict_counts from anon, authenticated;
grant select on public.zad_twin_verdict_counts to service_role;

-- كاتب العامل: نسخة 20261203050000، بس «غلط» بقت أرقامها بتتحدّث (رأي العميل نفسه مابيتلمسش)، واللي اتقال عليه «غلط» قبل كده مابيتمسحش.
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
     and t.wrong_times = 0
     and not exists (select 1 from jsonb_array_elements(v_rows) r where r ->> 'key' = t.key);
  insert into public.zad_household_twin as t (user_id, trait, key, value, evidence_count, window_days, confidence)
  select p_user, 'staple', r ->> 'key', r -> 'value', (r ->> 'evidence_count')::integer, (r ->> 'window_days')::integer,
         (r ->> 'confidence')::numeric
    from jsonb_array_elements(v_rows) r
  on conflict (user_id, member_id, trait, key) do update
    set value = excluded.value, evidence_count = excluded.evidence_count, window_days = excluded.window_days,
        confidence = excluded.confidence, computed_at = now();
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
  v_was_wrong boolean;
  v_muted boolean;
begin
  if v_verdict is null or v_verdict not in ('right', 'wrong', 'clear') then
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
  v_was_wrong := coalesce(v_row.user_override ->> 'verdict' = 'wrong', false);
  v_muted := coalesce(public.zad_twin_muted_until(v_row.user_override) > now(), false);
  if v_verdict = 'clear' then
    -- تراجع عن «غلط» بس (ضغطة بالغلط أو «رجّعها»)، فمابتتحسبش في القياس. غير كده مفيش حاجة تتشال.
    if v_was_wrong then
      update public.zad_household_twin
         set user_override = null, wrong_times = greatest(wrong_times - 1, 0)
       where id = v_row.id;
    end if;
  elsif v_muted and v_verdict = 'right' then
    return jsonb_build_object('ok', false, 'reason', 'twin_marked_wrong');
  elsif not v_muted and (v_verdict = 'wrong' or (v_row.user_override ->> 'verdict') is distinct from v_verdict) then
    -- «غلط» بعد ما المدة خلصت = كتم جديد ٣٠ يوم ومرة تانية في القياس.
    update public.zad_household_twin
       set user_override = jsonb_build_object('verdict', v_verdict, 'at', now(), 'confidence', confidence),
           wrong_times = wrong_times + (v_verdict = 'wrong')::integer
     where id = v_row.id;
  end if;
  return jsonb_build_object('ok', true, 'row_id', v_row.id, 'payload', p_payload || jsonb_build_object(
    'row_id', v_row.id, 'trait', v_row.trait, 'key', v_row.key, 'before', v_row.user_override,
    'after', (select user_override from public.zad_household_twin where id = v_row.id)));
end;
$fn$;
revoke all on function public.zad_twin_apply_verdict(uuid, jsonb) from public, anon, authenticated, service_role;
