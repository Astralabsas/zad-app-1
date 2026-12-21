-- Fixed-JSON stand-ins for the four views zad_view_today reads; the test swaps them per case via a settings table. Scratch only.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated; end if;
            if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon; end if; end $$;
create table public.today_fake (view_name text primary key, body jsonb, boom boolean not null default false);
insert into public.today_fake(view_name) values ('money'), ('house'), ('pharmacy'), ('pantry');
create function public.today_fake_get(p text) returns jsonb language plpgsql stable as $$
declare r public.today_fake; begin
  select * into r from public.today_fake where view_name = p;
  if r.boom then raise exception 'boom'; end if; return r.body; end $$;
create function public.zad_view_money() returns jsonb language sql stable as $$ select public.today_fake_get('money') $$;
create function public.zad_view_house() returns jsonb language sql stable as $$ select public.today_fake_get('house') $$;
create function public.zad_view_pharmacy() returns jsonb language sql stable as $$ select public.today_fake_get('pharmacy') $$;
create function public.zad_view_pantry() returns jsonb language sql stable as $$ select public.today_fake_get('pantry') $$;
