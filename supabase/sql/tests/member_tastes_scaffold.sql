-- Scratch only, after member_traits_scaffold + 20261205200000: what 20261209000200_member_tastes.sql needs.
-- The door itself is stubbed down to its trait domain; zad_commit_my_intent is the real one from the migration.
\set ON_ERROR_STOP on
create table public.zad_household_traits (id uuid primary key);
create function public.zad_commit_intent(p_intent jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  return public.zad_intent_trait(coalesce(auth.uid(), (p_intent ->> 'user_id')::uuid), p_intent ->> 'kind', p_intent -> 'payload', now());
end $$;
