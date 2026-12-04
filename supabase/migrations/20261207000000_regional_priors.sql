-- E33-3 (7.3): البذرة الثقافية حسب البلد، وسؤال العربية.
--   * zad_regional_priors: قراية بس للتطبيق. البذرة = أمثلة المالك بالحرف (ZAD_E33_DIGITAL_TWIN.md، الركيزة ١)،
--     ومفيش أي صف زيادة: لا مناسبات ولا تواريخ ولا مواصلات من عندنا.
--   * وزنها بيقل مع ملاحظات البيت وقت القراية: zad-brain/regionalPriors.ts.
--   * has_car: «اللي يتسأل مايتفترضش». null = لسه ماتسألش. حجم الأسرة (household_size) بيتسأل من قبل.

create table if not exists public.zad_regional_priors (
  country text not null check (country ~ '^[A-Z]{2}$'),
  kind text not null check (kind in ('staple', 'meal', 'season', 'transport')),
  key text not null check (char_length(btrim(key)) between 1 and 60),
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  weight numeric(4, 3) not null default 1 check (weight between 0 and 1),
  source text not null check (char_length(source) between 1 and 80),
  updated_at timestamptz not null default now(),
  primary key (country, kind, key)
);
alter table public.zad_regional_priors enable row level security;
drop policy if exists regional_priors_read on public.zad_regional_priors;
create policy regional_priors_read on public.zad_regional_priors for select to authenticated using (true);
revoke all on public.zad_regional_priors from anon, authenticated;
grant select on public.zad_regional_priors to authenticated, service_role;

insert into public.zad_regional_priors (country, kind, key, data, source)
values
  ('EG', 'staple', 'مكرونة', '{}', 'owner_2026_12_02'),
  ('EG', 'staple', 'عيش', '{}', 'owner_2026_12_02'),
  ('EG', 'staple', 'شاي', '{}', 'owner_2026_12_02'),
  ('EG', 'meal', 'فول وطعمية', '{}', 'owner_2026_12_02'),
  ('EG', 'meal', 'محشي', '{"when": ["friday", "winter"]}', 'owner_2026_12_02'),
  ('SA', 'staple', 'رز', '{}', 'owner_2026_12_02'),
  ('SA', 'staple', 'قهوة', '{}', 'owner_2026_12_02'),
  ('SA', 'staple', 'تمر', '{}', 'owner_2026_12_02'),
  ('SA', 'meal', 'معصوب وتميس', '{}', 'owner_2026_12_02'),
  ('TR', 'staple', 'سميت', '{}', 'owner_2026_12_02'),
  ('TR', 'staple', 'أجبان', '{}', 'owner_2026_12_02'),
  ('TR', 'staple', 'شاي', '{}', 'owner_2026_12_02')
on conflict (country, kind, key) do nothing;

alter table public.zad_customer_profile add column if not exists has_car boolean;
