-- البند ١١: سجل قياس ZAD_LAYERED_SOLVE وZAD_HYBRID_MEMORY (zad-brain action or_measure). الفلاجات مابتتفتحش من هنا أبداً.
create table if not exists public.zad_or_measurements (
  id bigint generated always as identity primary key,
  measured_at timestamptz not null default now(),
  kind text not null check (kind in ('layered_solve', 'hybrid_memory')),
  n int not null check (n >= 0),
  households int not null check (households >= 0),
  passed boolean not null default false,
  reason text not null,
  detail jsonb not null default '{}'::jsonb
);

create index if not exists zad_or_measurements_kind_at_idx on public.zad_or_measurements (kind, measured_at desc);

alter table public.zad_or_measurements enable row level security;
-- من غير policies وبدون صلاحيات للعميل: service_role بس (الكرون).
revoke all on public.zad_or_measurements from public, anon, authenticated;
