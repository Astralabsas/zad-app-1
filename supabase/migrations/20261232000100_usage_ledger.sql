-- دفتر الاستهلاك (الخطة ١.١٣): صف لكل نداء موديل بتكلفته. تسجيل بس، من غير سقف ولا واجهة.
-- cost_usd بيتحسب وقت الإدخال من zad_model_prices بالسعر الساري وقت `at`، وnull لو الموديل مالوش سعر.
-- household_id: لو مااتبعتش بنجيبه من family_members (عيلة العميل)، وإلا null (بيت الفرد = user_id في الـview).
-- كتابة وقراية بـservice_role بس؛ المسح مع الحساب بـcascade.

create table if not exists public.zad_usage_ledger (
  id bigserial primary key,
  user_id uuid references auth.users(id) on delete cascade,
  household_id uuid,
  at timestamptz not null default now(),
  source text not null,
  kind text not null,
  provider text,
  model text,
  input_tokens int,
  output_tokens int,
  units numeric,
  cost_usd numeric(12, 6),
  request_key text
);

create unique index if not exists zad_usage_ledger_request_key
  on public.zad_usage_ledger (request_key, kind, model) where request_key is not null;
create index if not exists zad_usage_ledger_user_at on public.zad_usage_ledger (user_id, at);

alter table public.zad_usage_ledger enable row level security;
revoke all on public.zad_usage_ledger from anon, authenticated;
grant all on public.zad_usage_ledger to service_role;
grant usage, select on sequence public.zad_usage_ledger_id_seq to service_role;

create or replace function public.zad_usage_record(
  p_user uuid, p_source text, p_kind text, p_provider text default null, p_model text default null,
  p_input_tokens int default null, p_output_tokens int default null, p_units numeric default null,
  p_request_key text default null, p_at timestamptz default now()
) returns void
language plpgsql
security definer
set search_path to 'public'
as $$
declare v_cost numeric;
begin
  if p_kind = 'model' and p_model is not null then
    select (coalesce(p_input_tokens, 0) * pr.input_usd_per_m + coalesce(p_output_tokens, 0) * pr.output_usd_per_m) / 1e6
      into v_cost
      from public.zad_model_prices pr
     where pr.model = p_model and p_at::date >= pr.valid_from and (pr.valid_until is null or p_at::date <= pr.valid_until)
     order by pr.valid_from desc limit 1;
  end if;
  insert into public.zad_usage_ledger
    (user_id, household_id, at, source, kind, provider, model, input_tokens, output_tokens, units, cost_usd, request_key)
  values
    (p_user, (select fm.family_id from public.family_members fm where fm.user_id = p_user limit 1), p_at, p_source, p_kind,
     p_provider, p_model, p_input_tokens, p_output_tokens, p_units, v_cost, p_request_key)
  on conflict (request_key, kind, model) where request_key is not null do nothing;
end $$;

revoke all on function public.zad_usage_record(uuid, text, text, text, text, int, int, numeric, text, timestamptz)
  from public, anon, authenticated;
grant execute on function public.zad_usage_record(uuid, text, text, text, text, int, int, numeric, text, timestamptz)
  to service_role;

create or replace view public.zad_usage_cost_by_household_month with (security_invoker = true) as
  select coalesce(household_id, user_id) as household_id, date_trunc('month', at) as month,
         sum(cost_usd) as cost_usd, count(*) as calls
    from public.zad_usage_ledger group by 1, 2;

create or replace view public.zad_usage_cost_by_user_month with (security_invoker = true) as
  select user_id, date_trunc('month', at) as month, sum(cost_usd) as cost_usd, count(*) as calls
    from public.zad_usage_ledger group by 1, 2;

revoke all on public.zad_usage_cost_by_household_month, public.zad_usage_cost_by_user_month from anon, authenticated;
grant select on public.zad_usage_cost_by_household_month, public.zad_usage_cost_by_user_month to service_role;
