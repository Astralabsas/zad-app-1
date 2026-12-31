-- «ده المرتب؟» was dropped by the day's message cap. The code no longer holds it; the ones dropped in the last two days
-- are asked now. created_at moves because the sender ignores a moment older than six hours.
update public.zad_voice_moments
   set status = 'pending', error = null, claimed_at = null, created_at = now()
 where moment = 'salary_cycle' and status = 'skipped' and error = 'daily_cap'
   and created_at > now() - interval '2 days';
