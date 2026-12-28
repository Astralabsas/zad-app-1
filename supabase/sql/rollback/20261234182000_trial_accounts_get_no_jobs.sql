-- Rollback of 20261234182000: every account gets the background jobs again, made-up ones too.
create or replace function public.zad_account_silent(p_user uuid, p_grace_days integer default 3)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (select 1 from zad_users u where u.id = p_user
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
    );
$$;

create or replace function public.zad_home_states_due(p_version int default null, p_limit int default 10)
returns table (user_id uuid)
language sql
stable
security definer
set search_path to 'public'
as $$
  select h.user_id
    from public.zad_home_state h
   where h.computed_at is null
      or (h.dirty_at > h.computed_at
          and (h.dirty_at < now() - interval '3 minutes' or h.computed_at < now() - interval '15 minutes'))
      or (p_version is not null and h.version is distinct from p_version)
      or (h.computed_at < now() - interval '6 hours' and h.dirty_at > now() - interval '30 days')
   order by h.dirty_at desc
   limit greatest(least(coalesce(p_limit, 10), 50), 1);
$$;

drop function if exists public.zad_account_parked(uuid);
