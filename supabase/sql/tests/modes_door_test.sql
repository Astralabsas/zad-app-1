-- 3.1ب: mode.broke_set وsavings.challenge_added/updated من الباب. بعد سلسلة family_buttons (…20261231100000) + 20261232100000. Scratch بس.
\set ON_ERROR_STOP on
create table public.zad_broke_mode (
  user_id uuid primary key references auth.users(id) on delete cascade, started_at timestamptz not null default now(),
  ends_at timestamptz not null, ended_at timestamptz, cash_left numeric(14, 2) check (cash_left is null or cash_left >= 0),
  daily_cap numeric(14, 2) check (daily_cap is null or daily_cap >= 0), currency text check (currency is null or char_length(currency) <= 10),
  source text not null default 'app' check (source in ('app', 'voice', 'chat', 'telegram')), updated_at timestamptz not null default now(),
  check (ends_at > started_at));
create table public.zad_savings_challenges (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, started_on date not null,
  length_days int not null default 30 check (length_days between 7 and 90), daily_cap numeric(14, 2) not null check (daily_cap >= 0),
  currency text check (currency is null or char_length(currency) <= 10),
  status text not null default 'active' check (status in ('active', 'completed', 'abandoned')),
  days_won int not null default 0, days_lost int not null default 0, streak int not null default 0, best_streak int not null default 0,
  last_evaluated_on date, source text not null default 'app' check (source in ('app', 'voice', 'chat', 'telegram')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index on public.zad_savings_challenges (user_id) where status = 'active';

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.ci(j text) returns jsonb language sql as $$ select zad_commit_intent(j::jsonb) $$;

-- وضع مفلس: تشغيل، إعادة بـevent id تاني (نفس الصف)، تكرار نفس الـevent id، إطفاء.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m1","payload":{"on":true,"ends_at":"2099-01-01T00:00:00Z","cash_left":500,"daily_cap":20,"currency":"EGP","source":"app"}}') ->> 'ok')::boolean, 'broke on');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m2","payload":{"on":true,"ends_at":"2099-02-01T00:00:00Z","cash_left":400}}') ->> 'ok')::boolean, 'broke on again');
select pg_temp.check((select count(*) = 1 and bool_and(cash_left = 400 and daily_cap is null and ended_at is null) from zad_broke_mode where user_id = '11111111-1111-1111-1111-111111111111'), 'one row, replaced');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m1","payload":{"on":false}}') ->> 'duplicate')::boolean, 'same event id is a duplicate');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m3","payload":{"on":false}}') ->> 'ok')::boolean, 'broke off');
select pg_temp.check((select ended_at is not null from zad_broke_mode where user_id = '11111111-1111-1111-1111-111111111111'), 'ended');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"mode.broke_set","client_event_id":"m4","payload":{"on":false}}') ->> 'ok')::boolean, 'off with no row is ok');
select pg_temp.check((select count(*) = 0 from zad_broke_mode where user_id = '22222222-2222-2222-2222-222222222222'), 'off wrote no row');
-- مرفوض.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m5","payload":{"on":true,"ends_at":"2000-01-01T00:00:00Z"}}') ->> 'reason') = 'ends_at_invalid', 'ends in the past');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m6","payload":{"on":true,"ends_at":"2099-01-01T00:00:00Z","cash_left":-1}}') ->> 'reason') = 'amount_invalid', 'negative cash');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m7","payload":{"on":"yes"}}') ->> 'reason') = 'on_invalid', 'on must be boolean');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"mode.broke_set","client_event_id":"m8","payload":{"on":true,"ends_at":"2099-01-01T00:00:00Z","source":"x"}}') ->> 'reason') = 'bad_payload', 'source list');

-- التحدي: إضافة بـid العميل (مرتين = صف واحد)، تحدي تاني شغال مرفوض، ترك التحدي، وبعده تحدي جديد.
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_added","client_event_id":"c1","payload":{"id":"d1000000-0000-0000-0000-0000000000a1","started_on":"2026-12-14","length_days":30,"daily_cap":150,"currency":"EGP","source":"app"}}') ->> 'ok')::boolean, 'challenge add');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_added","client_event_id":"c2","payload":{"id":"d1000000-0000-0000-0000-0000000000a1","started_on":"2026-12-14","length_days":30,"daily_cap":150}}') ->> 'ok')::boolean, 'retry with a new event id');
select pg_temp.check((select count(*) = 1 and bool_and(streak = 0 and status = 'active' and daily_cap = 150) from zad_savings_challenges where user_id = '11111111-1111-1111-1111-111111111111'), 'one row');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_added","client_event_id":"c3","payload":{"id":"d1000000-0000-0000-0000-0000000000a2","started_on":"2026-12-14","length_days":30,"daily_cap":150}}') ->> 'reason') = 'challenge_already_active', 'second active refused');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"savings.challenge_updated","client_event_id":"c4","payload":{"id":"d1000000-0000-0000-0000-0000000000a1","status":"abandoned"}}') ->> 'reason') = 'challenge_not_found', 'stranger cannot abandon');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"savings.challenge_added","client_event_id":"c5","payload":{"id":"d1000000-0000-0000-0000-0000000000a1","started_on":"2026-12-14","length_days":30,"daily_cap":1}}') ->> 'reason') = 'challenge_not_found', 'stranger cannot reuse an id');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_updated","client_event_id":"c6","payload":{"id":"d1000000-0000-0000-0000-0000000000a1","status":"completed"}}') ->> 'reason') = 'status_invalid', 'only abandoned');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_updated","client_event_id":"c7","payload":{"id":"d1000000-0000-0000-0000-0000000000a1","status":"abandoned"}}') ->> 'ok')::boolean, 'abandon');
select pg_temp.check((select status = 'abandoned' from zad_savings_challenges where id = 'd1000000-0000-0000-0000-0000000000a1'), 'abandoned');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_added","client_event_id":"c8","payload":{"id":"d1000000-0000-0000-0000-0000000000a2","started_on":"2026-12-14","length_days":30,"daily_cap":150}}') ->> 'ok')::boolean, 'new one after abandon');
select pg_temp.check((pg_temp.ci('{"user_id":"11111111-1111-1111-1111-111111111111","kind":"savings.challenge_added","client_event_id":"c9","payload":{"id":"x","started_on":"2026-12-14","length_days":30,"daily_cap":1}}') ->> 'reason') = 'challenge_id_invalid', 'id must be uuid');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"savings.challenge_added","client_event_id":"c10","payload":{"id":"d1000000-0000-0000-0000-0000000000a3","started_on":"2026-12-14","length_days":3,"daily_cap":1}}') ->> 'reason') = 'challenge_length_invalid', 'length 7..90');
select pg_temp.check((pg_temp.ci('{"user_id":"22222222-2222-2222-2222-222222222222","kind":"savings.challenge_added","client_event_id":"c11","payload":{"id":"d1000000-0000-0000-0000-0000000000a3","started_on":"2026-12-14","length_days":30,"daily_cap":-5}}') ->> 'reason') = 'challenge_cap_invalid', 'cap not negative');

-- دالة المجال مقفولة على السيرفر نفسه.
set role service_role;
do $$ begin
  perform zad_intent_modes('11111111-1111-1111-1111-111111111111', 'mode.broke_set', '{}'::jsonb, now());
  raise exception 'FAILED: service_role can call zad_intent_modes';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'modes_door: all checks passed';
