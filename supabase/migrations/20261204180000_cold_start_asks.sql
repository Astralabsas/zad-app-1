-- E28-2: «العميل الجديد بيتسأل سؤالين بداية بالكتير». صف لكل سؤال اتبعت فعلاً (السيرفر هو اللي بيكتبه ويبعته).
-- المفتاح (user_id, key) + مفتاحين مسموحين بس ⇒ كل سؤال مرة، واتنين بالكتير للأبد.
-- المستهلك: zad-brain (coldStartAsk.ts) في الشات ولحظات السؤال. العميل مابيقراهوش ومابيكتبهوش.
create table if not exists public.zad_cold_start_asks (
  user_id uuid not null references auth.users(id) on delete cascade,
  key text not null check (key in ('income_source', 'pay_day')),
  channel text not null check (channel in ('chat', 'moment')),
  asked_at timestamptz not null default now(),
  primary key (user_id, key)
);

alter table public.zad_cold_start_asks enable row level security;
revoke all on public.zad_cold_start_asks from public, anon, authenticated;
grant select, insert, delete on public.zad_cold_start_asks to service_role;
