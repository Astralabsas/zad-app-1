-- E29-3: invited_by (20261202010000) فوق سلسلة appointment_occurrence_test. Never against live.
\set ON_ERROR_STOP on
alter table public.family_members add column invited_by uuid;
