-- Migration 20261231999000. Run after scratch_scaffold.sql, brain_cost_scaffold.sql, 20261025050500_brain_cost.sql.
\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

do $$
declare
  a uuid := '00000000-0000-0000-0000-0000000000a1';
  n int; c numeric;
begin
  insert into auth.users (id) values (a) on conflict do nothing;

  -- known model: cost from the price valid at `at` (gemini-3.1-flash-lite: 0.25 in, 1.50 out per M)
  perform public.zad_usage_record(a, 'zad-brain', 'model', 'gemini', 'gemini-3.1-flash-lite', 1000000, 1000000, null, null, '2026-11-01');
  select cost_usd into c from public.zad_usage_ledger where user_id = a and model = 'gemini-3.1-flash-lite';
  assert c = 1.75, 'known model priced, got ' || coalesce(c::text, 'null');

  -- the price valid on that date, not today's (gemini-3.6-flash steps 0.75/3.75 -> 1.50/7.50 on 2027-01-01)
  perform public.zad_usage_record(a, 'zad-brain', 'model', 'gemini', 'gemini-3.6-flash', 1000000, 0, null, null, '2026-11-01');
  perform public.zad_usage_record(a, 'zad-brain', 'model', 'gemini', 'gemini-3.6-flash', 1000000, 0, null, null, '2027-02-01');
  assert (select array_agg(cost_usd order by at) from public.zad_usage_ledger where model = 'gemini-3.6-flash') = array[0.75, 1.5]::numeric[],
    'price follows the date';

  -- unknown model: null cost, row still written
  perform public.zad_usage_record(a, 'zad-brain', 'model', 'groq', 'no-such-model', 10, 10);
  select count(*) into n from public.zad_usage_ledger where model = 'no-such-model' and cost_usd is null;
  assert n = 1, 'unknown model gives null cost';

  -- duplicate request_key (same kind+model) is ignored; null keys never collide
  perform public.zad_usage_record(a, 'core-intelligence', 'model', 'gemini', 'gemini-3.1-flash-lite', 1, 1, null, 'req-1');
  perform public.zad_usage_record(a, 'core-intelligence', 'model', 'gemini', 'gemini-3.1-flash-lite', 1, 1, null, 'req-1');
  select count(*) into n from public.zad_usage_ledger where request_key = 'req-1';
  assert n = 1, 'duplicate request_key ignored, got ' || n;
  perform public.zad_usage_record(a, 'zad-brain', 'model', 'gemini', 'no-such-model', 1, 1);
  select count(*) into n from public.zad_usage_ledger where model = 'no-such-model';
  assert n = 2, 'null request_key never dedups';

  -- views group and sum
  select calls into n from public.zad_usage_cost_by_user_month where user_id = a and month = '2026-11-01'::timestamptz;
  assert n >= 1, 'user view has the month';

  -- service role only
  assert not has_function_privilege('authenticated', 'public.zad_usage_record(uuid,text,text,text,text,int,int,numeric,text,timestamptz)', 'execute'),
    'authenticated cannot record';
  assert not has_table_privilege('authenticated', 'public.zad_usage_ledger', 'select'), 'authenticated cannot read';
end $$;
