-- Runs between the old budget guard and 20261234000000: spend that must survive the migration.
update public.zad_google_budget set spent_usd = 0.40, calls_count = 7 where bucket = 'google_tts_paid';
