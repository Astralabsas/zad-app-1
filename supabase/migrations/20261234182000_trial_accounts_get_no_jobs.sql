-- Background work goes only to accounts somebody uses (28/12/2026).
--
-- 88 of the 140 accounts were made-up ones left by the live family trials. They got 145 of the 170 daily runs of the
-- last three days, and were 88 of the 120 homes whose whole picture (about 60 reads) is rebuilt every six hours.
--
-- An account is parked when it waits for deletion, or when it is a trial account (@zad-qa.invalid) older than a day: a
-- trial needs the jobs on its first day only. Chat, the app and the reminders of a parked account work as before, and
-- cancelling the deletion un-parks it.
--
-- Rollback: supabase/sql/rollback/20261234182000_trial_accounts_get_no_jobs.sql

create or replace function public.zad_account_parked(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (select 1 from public.zad_account_deletions d where d.user_id = p_user and d.status = 'pending')
      or exists (select 1 from auth.users t
                  where t.id = p_user and t.email like '%@zad-qa.invalid' and t.created_at < now() - interval '1 day');
$$;
revoke all on function public.zad_account_parked(uuid) from public, anon, authenticated;
grant execute on function public.zad_account_parked(uuid) to service_role;

-- As in 20261113140000, plus the first line. zad_active_user_ids and the voice moments ask this one.
create or replace function public.zad_account_silent(p_user uuid, p_grace_days integer default 3)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.zad_account_parked(p_user) or (
    exists (select 1 from zad_users u where u.id = p_user
              and u.created_at <= now() - make_interval(days => greatest(0, coalesce(p_grace_days, 3))))
    -- talked
    and not exists (select 1 from zad_brain_runs r where r.user_id = p_user and r.trigger = 'chat')
    and not exists (select 1 from zad_chat_turns c where c.user_id = p_user and c.role = 'user')
    and not exists (select 1 from telegram_checkin_prompts k where k.user_id = p_user and k.answered_at is not null)
    -- entered data
    and not exists (select 1 from zad_transactions x where x.user_id = p_user)
    and not exists (select 1 from zad_inventory i where i.user_id = p_user)
    and not exists (select 1 from zad_pharmacy_items p where p.user_id = p_user)
    and not exists (select 1 from zad_appointments a where a.user_id = p_user)
    and not exists (select 1 from zad_shopping_list s where s.user_id = p_user)
    and not exists (select 1 from zad_obligations o where o.user_id = p_user)
    and not exists (select 1 from zad_subscriptions b where b.user_id = p_user)
    -- part of a household with someone else: the house's messages are theirs too
    and not exists (
      select 1 from family_members me join family_members other
        on other.family_id = me.family_id and other.user_id is distinct from me.user_id
       where me.user_id = p_user
    )
  );
$$;

-- As in 20261234180000, plus the last condition.
create or replace function public.zad_home_states_due(p_version int default null, p_limit int default 10)
returns table (user_id uuid)
language sql
stable
security definer
set search_path to 'public'
as $$
  select h.user_id
    from public.zad_home_state h
   where (h.computed_at is null
      or (h.dirty_at > h.computed_at
          and (h.dirty_at < now() - interval '3 minutes' or h.computed_at < now() - interval '15 minutes'))
      or (p_version is not null and h.version is distinct from p_version)
      or (h.computed_at < now() - interval '6 hours' and h.dirty_at > now() - interval '30 days'))
     and not public.zad_account_parked(h.user_id)
   order by h.dirty_at desc
   limit greatest(least(coalesce(p_limit, 10), 50), 1);
$$;
