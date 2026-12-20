-- After family_money_view_scaffold.sql: the accounts table with production's RLS, and a budget state that differs from the old body. Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
end $$;
create table public.zad_users (id uuid primary key, country text);
alter table public.zad_users enable row level security;
create policy zad_users_select on public.zad_users for select using (auth.uid() = id);
grant select on public.zad_users to authenticated;
create function public.zad_budget_state(p_user uuid, p_tz text default null)
returns jsonb language sql stable as $$
  select jsonb_build_object('currency', currency, 'monthly_limit', lim, 'spent', spent,
    'committed', committed, 'available', 2748)
  from public.fake_budget where user_id = p_user $$;
