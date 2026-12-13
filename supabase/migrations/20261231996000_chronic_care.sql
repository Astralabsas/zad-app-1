-- 2.10 (owner 13/12): Zad knows the conditions a person declared, and keeps a short list of follow-up checks
-- («آخر تراكمي إمتى؟»). General reminders only: no doses, no targets, no diagnosis. Server flag ZAD_CARE_PLANS (default off).
-- Rollback: flag off; zad_care_checks stays unused. The widened condition list is harmless (old values kept).

-- 1) more conditions (old values kept).
alter table public.zad_health_context drop constraint if exists zad_health_context_condition_check;
alter table public.zad_health_context add constraint zad_health_context_condition_check
  check (condition in ('diabetes', 'hypertension', 'allergy', 'pregnancy', 'thyroid', 'cholesterol', 'asthma', 'heart', 'kidney'));

-- the one door's health.context_set accepts the same list (textual patch of the live definition, fails loudly if it moved).
do $$
declare v_def text; v_new text;
begin
  v_def := pg_get_functiondef('public.zad_intent_health(uuid, text, jsonb, timestamptz)'::regprocedure);
  v_new := replace(v_def, $a$('diabetes', 'hypertension', 'allergy', 'pregnancy')$a$,
                          $b$('diabetes', 'hypertension', 'allergy', 'pregnancy', 'thyroid', 'cholesterol', 'asthma', 'heart', 'kidney')$b$);
  if v_new = v_def then raise exception 'zad_intent_health condition list not found'; end if;
  execute v_new;
end $$;

-- 2) follow-up checks: when the person last did one (they said so), and how often it usually comes up.
create table if not exists public.zad_care_checks (
  user_id    uuid not null references auth.users(id) on delete cascade,
  condition  text not null,
  check_key  text not null check (length(check_key) between 1 and 40),
  last_done  date,
  every_days int not null check (every_days between 1 and 1100),
  updated_at timestamptz not null default now(),
  primary key (user_id, check_key)
);
alter table public.zad_care_checks enable row level security;
revoke all on public.zad_care_checks from anon, authenticated;
grant select on public.zad_care_checks to authenticated;
grant all on public.zad_care_checks to service_role;
drop policy if exists zad_care_checks_own on public.zad_care_checks;
create policy zad_care_checks_own on public.zad_care_checks for select to authenticated
  using (user_id = (select auth.uid()) or public.zad_family_i_can_see(user_id, 'medicines'));

-- 3) mark one done (or just create it): the caller only. A check not in the catalogue is refused by the server code;
--    here we only bound the values. Not through zad_commit_intent on purpose: no ledger event for a health follow-up.
create or replace function public.zad_care_check_done(p_condition text, p_check_key text, p_every_days int, p_done_on date default current_date)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if not public.zad_urgent_is_adult(v_uid) then return jsonb_build_object('ok', false, 'reason', 'guardian_required'); end if;
  if p_done_on is null or p_done_on > current_date + 1 or p_done_on < current_date - 3650 then
    return jsonb_build_object('ok', false, 'reason', 'bad_date');
  end if;
  insert into public.zad_care_checks (user_id, condition, check_key, last_done, every_days)
  values (v_uid, left(p_condition, 20), p_check_key, p_done_on, p_every_days)
  on conflict (user_id, check_key) do update set last_done = excluded.last_done, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.zad_care_check_done(text, text, int, date) from public, anon;
grant execute on function public.zad_care_check_done(text, text, int, date) to authenticated, service_role;

-- production check: the table is locked, the old condition still works, a new one works, then roll everything back.
do $$
declare v_u uuid := gen_random_uuid();
begin
  if (select relrowsecurity from pg_class where oid = 'public.zad_care_checks'::regclass) is not true then
    raise exception 'RLS off on zad_care_checks';
  end if;
  if has_table_privilege('anon', 'public.zad_care_checks', 'select') then raise exception 'anon can read'; end if;
  if has_table_privilege('authenticated', 'public.zad_care_checks', 'insert') then raise exception 'direct insert open'; end if;
  insert into auth.users (id) values (v_u);
  insert into public.zad_health_context (user_id, condition) values (v_u, 'diabetes'), (v_u, 'thyroid');
  insert into public.zad_care_checks (user_id, condition, check_key, last_done, every_days) values (v_u, 'diabetes', 'hba1c', current_date, 90);
  raise exception 'care_plans_check_ok';
exception when others then
  if sqlerrm <> 'care_plans_check_ok' then raise; end if;
end $$;
