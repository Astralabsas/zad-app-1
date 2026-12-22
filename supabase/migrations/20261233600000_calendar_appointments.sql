-- L3: device-calendar events become zad_appointments rows (source 'calendar'), so every
-- existing tool sees them. external_ref = "<eventId>:<beginMs>" from the phone, unique per user.
alter table public.zad_appointments drop constraint if exists zad_appointments_source_check;
alter table public.zad_appointments add constraint zad_appointments_source_check
  check (source in ('app', 'voice', 'chat', 'telegram', 'notification', 'calendar'));

alter table public.zad_appointments add column if not exists external_ref text
  check (external_ref is null or char_length(external_ref) <= 200);

create unique index if not exists zad_appointments_external_ref_uidx
  on public.zad_appointments (user_id, external_ref) where external_ref is not null;
