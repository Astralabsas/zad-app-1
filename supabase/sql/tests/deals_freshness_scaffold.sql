-- What zad_my_deals() reads that the deals scaffolds lack: the travel columns on zad_users.
alter table public.zad_users add column if not exists travel_country text;
alter table public.zad_users add column if not exists travel_since timestamptz;
