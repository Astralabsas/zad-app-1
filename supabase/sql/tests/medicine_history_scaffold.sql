-- zad_account_timezone بديلة لقاعدة السكراتش.
create or replace function public.zad_account_timezone(p_user uuid) returns text language sql stable as $$ select 'Africa/Cairo' $$;
create table public.zad_account_deletions (user_id uuid primary key, status text);
create table public.agent_actions (id serial, target_table text, target_id uuid, undone_at timestamptz);
