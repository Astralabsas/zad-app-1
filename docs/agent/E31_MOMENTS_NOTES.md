# E31 moments (branch feat/e31-moments)

## Done
- Code, migration 20261202180000, deno tests, SQL test + CI line.

## Root cause
- No channel: `processVoiceMoments` (voiceMoments.ts, `hasChannel` block) writes status `failed`, error `no channel (not composed)`.
  Channel = `momentChannels` (brainConsts.ts): FCM token or bound Telegram chat.
- Rain: `zad_enqueue_rain_soon` (20261115010000) enqueues only at local 9,12,15,18; `holdMoment` would also skip any night row as `quiet_hours`.

## Verified (EXIT codes)
- zad-brain `deno check index.ts` EXIT=0; `deno test --allow-all` EXIT=0 (2053 passed).

- Scratch SQL (zadpg): rain_every_hour_test EXIT=0, without the new migration EXIT=1, old rain_soon_test EXIT=0.

## Remaining
- Nothing in this slice. Not pushed, no PR. CI and production unverified.
- Open: eval in 20261024231500 counts `no_channel` only where status='failed'; now reads 0.
