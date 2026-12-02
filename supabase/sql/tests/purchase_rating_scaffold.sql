-- 20261202100000 (تصنيف تجربة الشراء) فوق: events_ledger_scaffold + events_ledger + household_traits + member_facts + events_trace_id +
-- family_buttons_scaffold + family_buttons_door. بيزوّد اللي المايجريشن بتفترضه من مايجريشنات برا السلسلة دي: agent_actions وzad_trash
-- (شكل الحي، زي family_responsibility_scaffold) وzad_intent_member (نسخة 20261122230000 بالحرف). zad_round_mark مش موجودة عن قصد:
-- التراجع بيبلع غيابها. Never against live.
\set ON_ERROR_STOP on

create table public.agent_actions (
  id uuid primary key default gen_random_uuid(), user_id uuid not null, run_id uuid,
  source text not null default 'app_chat' check (source in ('app_chat','telegram','confirm','daily','event')),
  tool_name text not null, input jsonb not null default '{}'::jsonb, target_table text, target_id uuid,
  previous_state jsonb, new_state jsonb, status text not null default 'applied' check (status in ('applied','rejected','undone')),
  result_summary text, created_at timestamptz not null default now(), undone_at timestamptz,
  seq bigint generated always as identity, trace_id text);
create table public.zad_trash (
  id bigserial primary key, table_name text, row_id uuid, user_id uuid, row_data jsonb,
  deleted_at timestamptz default now(), restored_at timestamptz);

create function public.zad_intent_member(p_uid uuid, p_member text)
returns uuid language plpgsql stable set search_path = public as $fn$
declare v_id uuid;
begin
  begin v_id := btrim(p_member)::uuid; exception when others then return null; end;
  return (select m.id from public.zad_household_members m where m.id = v_id and m.user_id = p_uid and m.archived_at is null);
end;
$fn$;
