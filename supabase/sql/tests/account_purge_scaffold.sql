-- Scratch shapes for the account purge test: column types and the foreign keys / triggers that matter,
-- read off the live project 2026-12-03 (information_schema, pg_constraint). Never against a real database.
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
create schema auth;
create schema storage;
create schema zad_backup;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claims', true)::jsonb ->> 'sub', '')::uuid $$;
create table storage.objects (bucket_id text, name text);

create table zad_account_deletions (user_id uuid primary key, status text not null, requested_at timestamptz default now(),
  purge_at timestamptz not null, cancelled_at timestamptz, purged_at timestamptz, telegram_chat_id bigint, last_error text);
create table zad_deletion_audit (id bigint generated always as identity, at timestamptz default now(), event text, owner_id uuid);
create function zad_audit_write(p_event text, p_table text, p_row_id text, p_owner uuid, p_at timestamptz) returns void
  language sql as $$ insert into zad_deletion_audit (event, owner_id) values (p_event, p_owner) $$;

create table family_groups (id uuid primary key default gen_random_uuid(), invite_code text, created_by uuid, invite_issued_by uuid);
create table family_members (id uuid primary key default gen_random_uuid(), family_id uuid references family_groups on delete cascade,
  user_id uuid, role text default 'member', invited_by uuid, created_at timestamptz default now());
create function zad_family_drop_if_empty() returns trigger language plpgsql as $$ begin
  delete from family_groups g where g.id = old.family_id and not exists (select 1 from family_members where family_id = old.family_id);
  return null; end $$;
create trigger drop_empty after delete on family_members for each row execute function zad_family_drop_if_empty();
create table family_chores (id uuid primary key default gen_random_uuid(), family_id uuid, assigned_to uuid not null, title text,
  completed_by uuid, assigned_by uuid, reward_paid_to uuid, source_kind text, source_ref uuid);
create table family_goals (id uuid primary key default gen_random_uuid(), family_id uuid);
create table shared_grocery_list (id uuid primary key default gen_random_uuid(), family_id uuid, added_by uuid, item_name text);
create table family_school_timetable (id uuid primary key default gen_random_uuid(), family_id uuid, member_id uuid not null);
create table family_pending_invites (id uuid primary key default gen_random_uuid(),
  family_id uuid not null references family_groups on delete cascade, invited_by uuid not null, used_by uuid);
create table chat_messages (id uuid primary key default gen_random_uuid(), family_id uuid, sender_id text, message text,
  message_type text, metadata text);
create table zad_family_message_receipts (message_id uuid not null references chat_messages on delete cascade, user_id uuid not null,
  family_id uuid not null);
create table zad_sos_acks (message_id uuid not null references chat_messages on delete cascade, user_id uuid not null, family_id uuid not null);
create table zad_family_links (id uuid primary key default gen_random_uuid(),
  family_id uuid not null references family_groups on delete cascade, other_family_id uuid references family_groups on delete cascade,
  status text not null, invited_by uuid not null, accepted_by uuid, revoked_by uuid);
create table zad_family_zones (id uuid primary key default gen_random_uuid(), family_id uuid not null references family_groups on delete cascade,
  member_id uuid not null references auth.users on delete cascade, created_by uuid not null references auth.users on delete cascade);
create table zad_guardian_proposals (id bigint generated always as identity, decided_by uuid);

create table zad_users (id uuid primary key references auth.users on delete cascade);
create table zad_user_budget (user_id uuid primary key, budget double precision);
create table zad_household_members (id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade, kind text not null, unique (id, user_id));
create function zad_self_member(p_user uuid) returns uuid language plpgsql as $$
declare v uuid; begin
  select id into v from zad_household_members where user_id = p_user and kind = 'self';
  if v is null then insert into zad_household_members (user_id, kind) values (p_user, 'self') returning id into v; end if;
  return v; end $$;
create table zad_inventory (id uuid primary key default gen_random_uuid(), user_id uuid not null,
  family_id uuid references family_groups on delete set null, member_id uuid, item_name text,
  foreign key (member_id, user_id) references zad_household_members (id, user_id) on delete cascade);
create table zad_shopping_list (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users on delete cascade,
  family_id uuid references family_groups on delete set null, item_name text, is_purchased boolean default false);
create unique index zad_shopping_list_unique_open_item on zad_shopping_list (user_id, lower(trim(both from item_name))) where is_purchased = false;
create function populate_family_inventory() returns trigger language plpgsql as $$ begin
  select family_id into new.family_id from family_members where user_id = new.user_id limit 1;
  return new; end $$;
create trigger populate_inv before insert or update on zad_inventory for each row execute function populate_family_inventory();
create trigger populate_shop before insert or update on zad_shopping_list for each row execute function populate_family_inventory();
create table zad_pharmacy_items (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users on delete cascade, name text);
create table zad_trash (id bigint generated always as identity, user_id uuid not null, row_data jsonb);

create table zad_transactions (user_id uuid);
create table zad_subscriptions (user_id uuid);
create table app_notifications (user_id uuid);
create table affiliate_clicks (user_id uuid);
create table affiliate_catalog_requests (user_id uuid);
create table zad_deal_reports (user_id uuid);
create table zad_family_join_attempts (user_id uuid);
create table zad_health_daily (user_id uuid);
create table zad_energy_ledger (user_id uuid);
create table zad_bandit_state (user_id uuid);
create table zad_bandit_shown (user_id uuid);
create table zad_goal_offers (user_id uuid);
create table zad_support_access_log (id bigint generated always as identity, user_id uuid, query text);
create table zad_backup.family_members_20261102 (user_id uuid);
create table zad_backup.family_groups_20261102 (id uuid, created_by uuid);
