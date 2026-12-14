-- خطة ٣.١أ: جداول مبسطة للتريجر. بعد events_ledger_scaffold.sql و20261121160000_events_ledger.sql. قاعدة سكراتش بس.
\set ON_ERROR_STOP on
create table public.zad_shopping_list (id uuid primary key default gen_random_uuid(), user_id uuid, item_name text, quantity int, is_purchased boolean default false, updated_at timestamptz);
create table public.chat_messages (id uuid primary key default gen_random_uuid(), family_id uuid, sender_id text, message text not null);
create table public.zad_broke_mode (user_id uuid primary key, ended_at timestamptz);
grant select, insert, update, delete on public.zad_shopping_list, public.chat_messages, public.zad_broke_mode to authenticated, service_role;
-- «الباب»: security definer ومملوكة لـpostgres، بتكتب الصف وحدثها.
create function public.fake_door(p_uid uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.zad_shopping_list (user_id, item_name, quantity) values (p_uid, 'door', 1);
  insert into public.zad_events (user_id, member_id, client_event_id, kind, occurred_at, source)
  values (p_uid, public.zad_self_member(p_uid), 'door-1', 'shopping.added', now(), 'manual');
end $$;
grant execute on function public.fake_door(uuid) to authenticated;
