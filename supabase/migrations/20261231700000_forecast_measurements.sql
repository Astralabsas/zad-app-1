-- ٧٫٦ و١١: سجل القياسات الآلية للفلاجات المقفولة (twin_forecast_measure أولاً). السيرفر بس: RLS شغال ومفيش سياسة.
-- الفلاج مابيتفتحش لوحده: الصف بيقول passed + السبب، والمالك هو اللي يفتح بعد ما يقراه.

create table if not exists public.zad_forecast_measurements (
  id uuid primary key default gen_random_uuid(),
  kind text not null,
  n integer not null default 0,
  households integer not null default 0,
  passed boolean not null default false,
  reason text not null default '',
  detail jsonb not null default '{}'::jsonb,
  measured_at timestamptz not null default now()
);

create index if not exists zad_forecast_measurements_kind on public.zad_forecast_measurements (kind, measured_at desc);

alter table public.zad_forecast_measurements enable row level security;
revoke all on public.zad_forecast_measurements from anon, authenticated;
