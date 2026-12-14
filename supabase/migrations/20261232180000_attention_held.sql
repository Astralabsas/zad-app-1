-- 4.2 slice C: held items are kept for one evening digest line; the last 2 of the 6 slots are reserved for priority 'high'.
-- Held rows (held = true) never count toward the cap. zad_attention_digests = once-per-local-day claim. Retention 7 days.
-- Rollback: unset ZAD_ATTENTION_CAP; then drop function public.zad_attention_digest_claim(uuid); drop table public.zad_attention_digests;
-- alter table public.zad_attention_sends drop column held, drop column title, drop column topic;
alter table public.zad_attention_sends
  add column if not exists held boolean not null default false,
  add column if not exists title text,
  add column if not exists topic text;

create table if not exists public.zad_attention_digests (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  created_at timestamptz not null default now(),
  primary key (user_id, day)
);
alter table public.zad_attention_digests enable row level security;
revoke all on public.zad_attention_digests from public, anon, authenticated;

-- owner can read their own held items (service writes only)
drop policy if exists zad_attention_sends_owner_read on public.zad_attention_sends;
create policy zad_attention_sends_owner_read on public.zad_attention_sends for select to authenticated using (user_id = (select auth.uid()));
grant select on public.zad_attention_sends to authenticated;

drop function if exists public.zad_attention_take(uuid, text, boolean);
create or replace function public.zad_attention_take(
  p_user uuid, p_channel text, p_critical boolean default false,
  p_priority text default 'normal', p_title text default null, p_topic text default null)
returns boolean
language plpgsql security definer set search_path = public, pg_catalog as $$
declare
  cap constant int := 6;
  reserve constant int := 2;
  tz text;
  day_start timestamptz;
  lim int;
begin
  if p_user is null then return false; end if;
  if not coalesce(p_critical, false) then
    perform pg_advisory_xact_lock(hashtextextended(p_user::text, 4200));
    select timezone into tz from public.zad_users where id = p_user;
    if tz is null or not public.zad_valid_timezone(tz) then tz := 'UTC'; end if;
    day_start := date_trunc('day', now() at time zone tz) at time zone tz;
    lim := case when p_priority = 'high' then cap else cap - reserve end;
    if (select count(*) from public.zad_attention_sends
         where user_id = p_user and not critical and not held and sent_at >= day_start) >= lim then
      if nullif(btrim(coalesce(p_title, '')), '') is not null then
        insert into public.zad_attention_sends (user_id, channel, held, title, topic)
        values (p_user, left(coalesce(p_channel, ''), 60), true, left(btrim(p_title), 120), left(nullif(btrim(coalesce(p_topic, '')), ''), 40));
      end if;
      return false;
    end if;
  end if;
  insert into public.zad_attention_sends (user_id, channel, critical)
  values (p_user, left(coalesce(p_channel, ''), 60), coalesce(p_critical, false));
  return true;
end $$;
revoke all on function public.zad_attention_take(uuid, text, boolean, text, text, text) from public, anon, authenticated;
grant execute on function public.zad_attention_take(uuid, text, boolean, text, text, text) to service_role;

-- Claims today's digest (once per local day) and returns the held items; empty when nothing held or already claimed.
create or replace function public.zad_attention_digest_claim(p_user uuid)
returns table(title text, topic text)
language plpgsql security definer set search_path = public, pg_catalog as $$
declare tz text; day_start timestamptz; d date;
begin
  if p_user is null then return; end if;
  delete from public.zad_attention_sends where user_id = p_user and held and sent_at < now() - interval '7 days';
  delete from public.zad_attention_digests where user_id = p_user and day < current_date - 7;
  select timezone into tz from public.zad_users where id = p_user;
  if tz is null or not public.zad_valid_timezone(tz) then tz := 'UTC'; end if;
  day_start := date_trunc('day', now() at time zone tz) at time zone tz;
  d := (now() at time zone tz)::date;
  if not exists (select 1 from public.zad_attention_sends s where s.user_id = p_user and s.held and s.sent_at >= day_start) then return; end if;
  insert into public.zad_attention_digests (user_id, day) values (p_user, d) on conflict do nothing;
  if not found then return; end if;
  return query select s.title, s.topic from public.zad_attention_sends s
    where s.user_id = p_user and s.held and s.sent_at >= day_start order by s.sent_at;
end $$;
revoke all on function public.zad_attention_digest_claim(uuid) from public, anon, authenticated;
grant execute on function public.zad_attention_digest_claim(uuid) to service_role;
