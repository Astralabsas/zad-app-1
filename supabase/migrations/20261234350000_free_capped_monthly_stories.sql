-- One-time data fix: December's monthly stories were dropped by the daily cap on 1 January
-- and kept their dedupe key, so they could never be queued again. Free the key the same way
-- the sender now does, so the next 18:00 enqueue (days 0-3 of the period) queues them again.
update public.zad_voice_moments
   set dedupe_key = dedupe_key || ':capped:' || id
 where moment = 'monthly_story'
   and status = 'skipped'
   and error = 'daily_cap'
   and dedupe_key not like '%:capped:%';
