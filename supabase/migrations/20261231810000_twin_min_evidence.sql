-- E33 7.8 owner rule: the twin never stores a pattern seen fewer than 3 times. Same writer as 20261231200000 plus an
-- evidence_count >= 3 floor (bad_rows otherwise), so no code path can persist a thinner pattern.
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
     or not p_traits <@ array['consumption', 'weekly_rhythm', 'season_rhythm', 'commitment', 'transport', 'spend_pattern', 'context_rhythm']
     or exists (select 1 from jsonb_array_elements(v_rows) r
                 where not coalesce(r ->> 'trait' = any (p_traits), false)
                    or coalesce((r ->> 'evidence_count')::integer, 0) < 3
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
