-- فوق سلسلة memory_fact_validity + 20261122150000: أقل أشكال محتاجها 20261231900000 (جداول إجابات الأزرار)
-- وبديل صغير لـzad_memory_replace_single (الأصلية في 20261120200000 مع السلة كلها).
\set ON_ERROR_STOP on

alter table public.zad_memory add column if not exists subject_kind text, add column if not exists suppress_until timestamptz;

create table public.zad_habit_trials (id uuid primary key, user_id uuid, status text, started_at timestamptz, ends_at timestamptz,
  decided_at timestamptz, kind text, category text, baseline_weekly numeric, result_weekly numeric, currency text);
create function public.zad_habit_trial_behaviour(p text) returns text language sql as $$ select p $$;
create function public.zad_habit_trial_amount(p text, p_value numeric, p_currency text) returns text language sql as $$ select p_value::text $$;

create table public.zad_house_learnings (id uuid primary key, user_id uuid, note text, answer text, answered_at timestamptz, evidence jsonb);

create table if not exists public.agent_tasks (id uuid primary key, user_id uuid, kind text);
create function public._agent_proactive_kind_label(p text) returns text language sql as $$ select p $$;

create function public.zad_memory_replace_single(p_user uuid, p_scope text, p_note text, p_confidence real)
returns uuid language sql security definer set search_path = public as $$
  insert into public.zad_memory (user_id, scope, note, confidence) values (p_user, p_scope, p_note, p_confidence) returning id $$;
revoke all on function public.zad_memory_replace_single(uuid, text, text, real) from public, anon, authenticated;
grant execute on function public.zad_memory_replace_single(uuid, text, text, real) to service_role;
