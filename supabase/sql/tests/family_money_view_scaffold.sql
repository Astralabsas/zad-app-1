-- خطة ١.٩. قاعدة سكراتش بس. الدوال المشتركة مستبدلة بنسخ مبسطة؛ الاختبار على zad_family_money_view.
\set ON_ERROR_STOP on
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
end $$;
create schema if not exists auth;
create table if not exists auth.users (id uuid primary key);
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claims', true)::jsonb ->> 'sub', '')::uuid $$;
grant usage on schema auth to authenticated;
grant usage on schema public to authenticated;

create table public.family_members (id uuid primary key default gen_random_uuid(), family_id uuid,
  user_id uuid, role text default 'member', alias text);
create table public.zad_family_shares (owner_id uuid, viewer_id uuid, scope text, status text);
-- بديل zad_budget_state_legacy: يقرا جدول بسيط بنفس مفاتيح الرد.
create table public.fake_budget (user_id uuid primary key, currency text, lim numeric, spent numeric, committed numeric);
create function public.zad_budget_state_legacy(p_user uuid, p_tz text default null)
returns jsonb language sql stable as $$
  select jsonb_build_object('currency', currency, 'monthly_limit', lim, 'spent', spent,
    'committed', committed, 'available', lim - spent - committed)
  from public.fake_budget where user_id = p_user $$;
create function public.zad_family_share_granted(p_viewer uuid, p_owner uuid, p_scope text)
returns boolean language sql stable as $$
  select p_viewer = p_owner or exists (select 1 from public.zad_family_shares s
    where s.owner_id = p_owner and s.viewer_id = p_viewer and s.scope = p_scope and s.status = 'granted') $$;
