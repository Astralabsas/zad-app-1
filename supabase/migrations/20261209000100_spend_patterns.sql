-- E33 7.11: نوع spend_pattern (بصمة الصرف ونقط الضعف) في zad_household_twin — update-behavior-profile/traits.ts.
-- نفس «ليه» و«غلط» بتوع باقي السمات. نسخة 20261203130000 + النوع. Idempotent.

alter table public.zad_household_twin drop constraint if exists zad_household_twin_trait_check;
alter table public.zad_household_twin add constraint zad_household_twin_trait_check
  check (trait in ('staple', 'consumption', 'weekly_rhythm', 'season_rhythm', 'commitment', 'transport', 'spend_pattern'));

create or replace function public.zad_twin_write_traits(p_user uuid, p_traits text[], p_rows jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_rows jsonb := p_rows;
begin
  if p_user is null or p_traits is null or v_rows is null or jsonb_typeof(v_rows) <> 'array'
     or not p_traits <@ array['consumption', 'weekly_rhythm', 'season_rhythm', 'commitment', 'transport', 'spend_pattern']
     or exists (select 1 from jsonb_array_elements(v_rows) r
                 where not coalesce(r ->> 'trait' = any (p_traits), false)
                    or r -> 'value' ->> 'last_seen' is null or r -> 'value' ->> 'cycle_days' is null) then
    raise exception 'bad_rows';
  end if;
  if public.zad_is_minor_user(p_user) then
    v_rows := '[]'::jsonb;
  end if;
  delete from public.zad_household_twin t
   where t.user_id = p_user and t.member_id is null and t.trait = any (p_traits) and t.user_override is null
     and t.wrong_times = 0
     and not exists (select 1 from jsonb_array_elements(v_rows) r where r ->> 'trait' = t.trait and r ->> 'key' = t.key);
  insert into public.zad_household_twin as t (user_id, trait, key, value, evidence_count, window_days, confidence)
  select p_user, r ->> 'trait', r ->> 'key', r -> 'value', (r ->> 'evidence_count')::integer,
         (r ->> 'window_days')::integer, (r ->> 'confidence')::numeric
    from jsonb_array_elements(v_rows) r
  on conflict (user_id, member_id, trait, key) do update
    set value = excluded.value, evidence_count = excluded.evidence_count, window_days = excluded.window_days,
        confidence = excluded.confidence, computed_at = now();
end;
$fn$;
revoke all on function public.zad_twin_write_traits(uuid, text[], jsonb) from public, anon, authenticated;
grant execute on function public.zad_twin_write_traits(uuid, text[], jsonb) to service_role;

-- نفس قاعدة zad_my_staples: مش باهت، ومش مكتوم بـ«غلط».
create or replace view public.zad_my_all_traits with (security_invoker = true) as
select t.id, t.user_id, t.trait, t.key, t.value, t.evidence_count, t.window_days,
       (t.value ->> 'last_seen')::date as last_seen, round(w.weight * 100)::integer as confidence_pct,
       nullif(t.user_override ->> 'verdict', 'wrong') as verdict, t.computed_at
  from public.zad_household_twin t
  cross join lateral (select public.zad_twin_weight(t.confidence, (t.value ->> 'last_seen')::date,
                                                    (t.value ->> 'cycle_days')::integer) as weight) w
  cross join lateral (select public.zad_twin_muted_until(t.user_override) as until) m
 where t.trait <> 'staple' and t.member_id is null and w.weight >= 0.25
   and (m.until is null or (m.until <= now() and t.computed_at >= m.until));
revoke all on public.zad_my_all_traits from anon, authenticated;
grant select on public.zad_my_all_traits to authenticated, service_role;

create or replace view public.zad_my_all_muted_traits with (security_invoker = true) as
select t.id, t.user_id, t.trait, t.key, t.value, public.zad_twin_muted_until(t.user_override) as muted_until
  from public.zad_household_twin t
 where t.trait <> 'staple' and t.member_id is null and public.zad_twin_muted_until(t.user_override) > now();
revoke all on public.zad_my_all_muted_traits from anon, authenticated;
grant select on public.zad_my_all_muted_traits to authenticated, service_role;

-- النسخ القديمة من التطبيق مابتعرفش النوع الجديد (وبتقع عليه): بتفضل تقرا من غيره، والجديدة بتقرا zad_my_all_*.
create or replace view public.zad_my_traits with (security_invoker = true) as
select * from public.zad_my_all_traits where trait <> 'spend_pattern';
create or replace view public.zad_my_muted_traits with (security_invoker = true) as
select * from public.zad_my_all_muted_traits where trait <> 'spend_pattern';
