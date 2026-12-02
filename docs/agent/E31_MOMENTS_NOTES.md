# E31 moments (branch feat/e31-moments)

## Done
- Steps 1-3 coded (voiceMoments.ts, weather.ts, 20261202180000_rain_every_hour.sql) with deno tests.

## Root cause
- No channel: `processVoiceMoments` (voiceMoments.ts, `hasChannel` block) writes status `failed`, error `no channel (not composed)`.
  Channel = `momentChannels` (brainConsts.ts): FCM token or bound Telegram chat.
- Rain: `zad_enqueue_rain_soon` (20261115010000) enqueues only at local 9,12,15,18; `holdMoment` would also skip any night row as `quiet_hours`.

## Verified (EXIT codes)
- zad-brain `deno check index.ts` EXIT=0; `deno test --allow-all` EXIT=0 (2053 passed).

## Remaining
- Scratch SQL test for hourly rain + line in .github/workflows/edge-functions.yml.
- Note: eval in 20261024231500 counts `no_channel` only where status='failed'; will now read 0.
