-- What 20261234080000 needs beyond jobs_in_parts_scaffold.sql.
\set ON_ERROR_STOP on
create schema if not exists auth;
create table if not exists auth.users (id uuid primary key);
