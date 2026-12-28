-- What 20261234182000 reads and silent_accounts_scaffold.sql does not have. Scratch only, never against live.
create schema if not exists auth;
create table auth.users (id uuid primary key, email text, created_at timestamptz not null default now());
create table zad_account_deletions (user_id uuid primary key, status text not null);
create table zad_home_state (user_id uuid primary key, version int, computed_at timestamptz, dirty_at timestamptz not null default now());
