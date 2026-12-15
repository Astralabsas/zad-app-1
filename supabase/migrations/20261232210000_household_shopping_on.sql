-- 4.4 (Opus decision for the owner, 15/12): turn the household shopping list on.
-- Rollback: update public.zad_server_flags set enabled = false where key = 'household_shopping';
insert into public.zad_server_flags (key, enabled) values ('household_shopping', true)
on conflict (key) do update set enabled = true;
