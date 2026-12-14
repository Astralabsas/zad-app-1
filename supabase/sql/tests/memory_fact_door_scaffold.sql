-- 3.4/3.7: أقل شكل لـzad_memory (RLS الحي: user_own_memory للمالك بس) ونسخة مصغّرة من zad_memory_upsert بنفس مرساة الـ patch.
-- فوق سلسلة modes_door (events_ledger_scaffold ... 20261232100000). Scratch بس.
\set ON_ERROR_STOP on
create table public.zad_memory (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  scope text not null default 'general',
  note text not null,
  confidence real not null default 0.5,
  evidence_count int not null default 1,
  last_seen timestamptz not null default now(),
  created_at timestamptz not null default now(),
  valid_from timestamptz not null default now(),
  valid_until timestamptz,
  superseded_by uuid,
  embedding text
);
alter table public.zad_memory enable row level security;
create policy user_own_memory on public.zad_memory for all
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.zad_memory to authenticated;

create function public.zad_memory_upsert(p_user uuid, p_scope text, p_note text, p_conf real default 0.5,
  p_family_id uuid default null::uuid, p_valid_until timestamptz default null)
returns text language plpgsql security definer set search_path to 'public', 'pg_temp' as $function$
declare
  v_id uuid;
  v_sim real;
begin
  select id, (case when note = p_note then 1.0 else 0.0 end)::real into v_id, v_sim
    from public.zad_memory where user_id = p_user and scope = p_scope and superseded_by is null limit 1;

  if v_id is not null and v_sim >= 0.6 then
    update public.zad_memory set evidence_count = evidence_count + 1, last_seen = now() where id = v_id;
    return 'strengthened';
  end if;

  insert into public.zad_memory(user_id, scope, note, confidence) values (p_user, p_scope, p_note, coalesce(p_conf, 0.5));
  return 'inserted';
end
$function$;
