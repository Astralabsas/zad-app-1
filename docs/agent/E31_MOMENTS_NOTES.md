# E31 moments (branch feat/e31-moments)

## Done
- Investigation only, no code change yet.

## Root cause
- No channel: `processVoiceMoments` (voiceMoments.ts, `hasChannel` block) writes status `failed`, error `no channel (not composed)`.
  Channel = `momentChannels` (brainConsts.ts): FCM token or bound Telegram chat.
- Rain: `zad_enqueue_rain_soon` (20261115010000) enqueues only at local 9,12,15,18; `holdMoment` would also skip any night row as `quiet_hours`.

## Verified (EXIT codes)
- None yet.

## Remaining
1. No channel => status `skipped`, SAME error string (zad_loop_guard matches `error like 'no channel%'`).
2. New migration > 20261202170000: enqueue rain every hour; keep child/travel exclusion and one-per-day.
3. Processor: compute rain before holdMoment; in quiet hours only heavy rain passes; one in-app row per day for rain.
4. Deno tests, scratch SQL test + line in .github/workflows/edge-functions.yml.
- Note: view/eval in 20261024231500 counts `no_channel` only where status='failed'; will read 0 after step 1.
