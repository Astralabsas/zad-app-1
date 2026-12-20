-- 8.5 and 8.2, owner's go-ahead on 20/12: the calm message between parents and the family council.
-- Rollback: update public.zad_server_flags set enabled = false where key in ('family_mesh', 'family_council');
-- and set ZAD_FAMILY_MESH=0 in supabase/flags.env.
insert into public.zad_server_flags (key, enabled, updated_at)
values ('family_mesh', true, now()), ('family_council', true, now())
on conflict (key) do update set enabled = true, updated_at = now();
