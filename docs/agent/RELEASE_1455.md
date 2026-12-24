# Release record: server fixes, PR #1455

Server only. No app release, no interface change, no AI budget change (#1458 stays out). It repairs existing faults; it
does not mean the product is finished.

## What goes live
| Part | Before (measured 23/12/2026) | After |
|---|---|---|
| Brain replies carry a JSON label | 252 replies in 24 h reached the app as text and the screens showed nothing | The current app reads them as data |
| Night and morning jobs in ten parts | 30 of 82 accounts at night, 24 of 35 in the morning | Every account once, each part under the platform limits |
| Alarm | Timed out 26 times of about 96, blind to failed calls and a spent budget | Reports failed jobs, lost accounts, failed calls and a spent budget |
| Admin alerts | "Bank reading switched off" and "receipt without prices" fired on healthy accounts | Fire on the real event only |
| Secrets in errors | The Telegram token could appear in error text | Hidden |
| Chat receipts | Status codes and notes meant for the model were shown to the customer | Removed |

## Proof before the merge
- App 1.3.0 is the code in `zad_flutter/lib` on `main`; this PR does not touch it.
- Old and new replies, current app, real Supabase library: `zad_flutter/test/app/brain_reply_compat_test.dart`.
- Failures are heard: `jobs_in_parts_test.sql`, `opsAlert_test.ts`, `dailyBrain_test.ts` (a worker stopped half way still
  leaves its record), `false_alerts_test.sql`.
- The way back: `jobs_rollback_test.sql`.

## Merge window
Not between 03:00 and 05:10 UTC: migrations go live a few minutes before the functions, and old code would run a ten-part
job ten times.

## After the deploy
1. The deploy job is green and `Live check` passes (it creates one throwaway account and deletes it).
2. `net._http_response` shows no new failures and brain replies are `application/json`.
3. Next morning: the ten night parts (03:17-03:26) and ten morning parts (04:50-04:59) ran, and no `job_lost:` rows remain.

## Rollback
Go back if app screens fail on brain replies, if a daily job reaches fewer accounts than before, or if chat errors rise.
1. New branch from `main`: revert the squash commit, then put back the migration files it removed (they are already
   applied; without them `supabase db push` refuses to run) and the test lines that use them.
2. Copy `supabase/sql/rollback/20261233900000_jobs_whole_again.sql` into a new migration with the next number, in the same PR.
3. Merge outside the window above. CI applies the migration, then deploys the functions.

The alert and pruning changes in the database work with the old code and stay. No customer data is changed by the release,
so nothing needs restoring.
