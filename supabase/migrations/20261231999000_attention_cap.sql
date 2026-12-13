-- 4.2 slice A: one daily attention cap per person across all proactive channels.
-- zad_attention_take records a proactive send and refuses a non-critical one once the
-- user's local day already holds the cap (6). Critical always passes and is recorded.
-- Callers only use it when ZAD_ATTENTION_CAP=1. Rollback: unset the flag; then
-- drop function public.zad_attention_take(uuid, text, boolean); drop table public.zad_attention_sends;

create table if not exists public.zad_attention_sends (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  channel text not null,
  critical boolean not null default false,
  sent_at timestamptz not null default now()
);
create index if not exists zad_attention_sends_user_sent_idx on public.zad_attention_sends (user_id, sent_at desc);
alter table public.zad_attention_sends enable row level security;
revoke all on public.zad_attention_sends from public, anon, authenticated;

create or replace function public.zad_attention_take(p_user uuid, p_channel text, p_critical boolean default false)
returns boolean
language plpgsql security definer set search_path = public, pg_catalog as $$
declare
  cap constant int := 6;
  tz text;
  day_start timestamptz;
begin
  if p_user is null then return false; end if;
  if not coalesce(p_critical, false) then
    perform pg_advisory_xact_lock(hashtextextended(p_user::text, 4200));
    select timezone into tz from public.zad_users where id = p_user;
    if tz is null or not public.zad_valid_timezone(tz) then tz := 'UTC'; end if;
    day_start := date_trunc('day', now() at time zone tz) at time zone tz;
    if (select count(*) from public.zad_attention_sends
         where user_id = p_user and not critical and sent_at >= day_start) >= cap then
      return false;
    end if;
  end if;
  insert into public.zad_attention_sends (user_id, channel, critical)
  values (p_user, left(coalesce(p_channel, ''), 60), coalesce(p_critical, false));
  return true;
end $$;
revoke all on function public.zad_attention_take(uuid, text, boolean) from public, anon, authenticated;
grant execute on function public.zad_attention_take(uuid, text, boolean) to service_role;
