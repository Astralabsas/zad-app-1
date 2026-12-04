-- 20261202120000 (خصوصية البيت وسجل «اتعلّمت إيه») فوق: events_ledger_scaffold + events_ledger + household_traits + member_facts +
-- events_trace_id + family_buttons_scaffold + family_buttons_door + purchase_rating_scaffold + household_traits_home_kinds +
-- purchase_rating + trait_decay. بيزوّد اللي المايجريشن بتفترضه من برا السلسلة دي: جداول الإشعارات (الأعمدة اللي المايجريشن بتلمسها بس،
-- بقيودها وFKs الحي) وzad_transactions ومجال money بديل بسيط (zad_intent_money الحقيقية برا السلسلة). Never against live.
\set ON_ERROR_STOP on

create table public.zad_notification_ingest_events (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  dedupe_hash text not null, package_name text not null, title text, body text not null, client_classification text,
  status text not null default 'received', fuzzy_tokens text[], created_at timestamptz not null default now(),
  unique (user_id, dedupe_hash));
create table public.zad_life_events (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  ingest_event_id uuid references public.zad_notification_ingest_events(id) on delete set null,
  kind text not null default 'appointment', title text not null, event_at timestamptz, place text, link text,
  status text not null default 'proposed', created_at timestamptz not null default now());
create table public.zad_notification_offers (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  ingest_event_id uuid, package_name text not null, item text, store text, code text, link text, expires_at timestamptz,
  created_at timestamptz not null default now(), unique (user_id, ingest_event_id));
create table public.zad_transactions (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  amount numeric not null, title text, created_at timestamptz not null default now());
create table public.zad_transaction_proposals (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  source_event_id uuid references public.zad_notification_ingest_events(id) on delete set null,
  status text not null default 'awaiting_confirmation' check (status in ('needs_classification', 'awaiting_confirmation', 'posted', 'rejected', 'expired')),
  title text not null default 'x', amount numeric, transaction_id uuid unique references public.zad_transactions(id) on delete set null);

-- مجال money بديل: بيكتب صف في zad_transactions ويرجّع before/after زي الحقيقي.
create function public.zad_intent_money(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb language plpgsql set search_path = public as $fn$
declare v public.zad_transactions%rowtype;
begin
  if p_kind <> 'money.logged' then return jsonb_build_object('ok', false, 'reason', 'unknown_kind'); end if;
  if (p_payload ->> 'amount') is null then return jsonb_build_object('ok', false, 'reason', 'amount_invalid'); end if;
  insert into public.zad_transactions (user_id, amount, title) values (p_uid, (p_payload ->> 'amount')::numeric, p_payload ->> 'title') returning * into v;
  return jsonb_build_object('ok', true, 'row_id', v.id, 'payload', jsonb_build_object('row_id', v.id, 'before', null::jsonb, 'after', to_jsonb(v)));
end $fn$;
