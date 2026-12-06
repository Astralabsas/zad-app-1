# Emulator backend check (owner runbook)

Extra stage of the workflow **Emulator visual check**
(`.github/workflows/emulator-visual-check.yml`). It signs in with a QA account
against the real backend on the emulator and walks the main screens: Home, the
other tabs, pantry, pharmacy, chef, glucose, memory, settings, store (nearby,
offers, prices), notifications, profile, brain hub. It saves a screenshot per
screen and a pass/fail summary.

It is **read only**: it opens pages and photographs them. It never taps save,
delete or buy. The list of screens is `zad_flutter/test/support/backend_routes.dart`;
`zad_flutter/test/architecture/backend_routes_test.dart` fails the build if a
route name looks like a write. (The app itself still does what it does on
open, for example refreshing its own cache and recording presence. The chef
screen may ask the model for suggestions when it opens.)

## 1. Create the QA account

1. Use a separate Supabase account on the production project (or a staging
   project), for example `qa+zad@yourdomain`, with a strong password used nowhere else.
2. Sign in once from a phone or the app, finish onboarding (name, country),
   and add a little data (a pantry item, a medicine, a glucose reading) so the
   screens have something to show.
3. Adult account, no child mode.

## 2. Add the four GitHub Secrets

Repo, Settings, Secrets and variables, Actions, New repository secret:

| Secret | Value |
|---|---|
| `ZAD_QA_URL` | the Supabase project URL |
| `ZAD_QA_KEY` | the anon (publishable) key |
| `ZAD_QA_EMAIL` | the QA account email |
| `ZAD_QA_PW` | the QA account password |

Values are never printed: they reach the app through a temporary
`--dart-define-from-file` that is deleted when the step ends, and GitHub masks
them in logs.

## 3. Run it

Actions, Emulator visual check, Run workflow. The backend stage runs after the
offline visual check. About 10 more minutes (a second emulator boot).

- **Missing any secret:** the stage is skipped, the job stays green, and the run
  shows the notice `skipped: no ZAD_QA secrets`.
- **Secrets present:** open the artifact **backend-check**:
  `screenshots-backend/*.png` (one per screen), `diag-backend/summary.md` and
  `results.txt` (`ZADBACKEND|PASS|name` or `ZADBACKEND|FAIL|name|reason`). The
  summary is also on the run page. The stage is `continue-on-error`, so a
  failing screen never turns the offline visual check red; read the summary.

## Files

- `zad_flutter/integration_test/backend_check_test.dart` (sign in, walk, print results)
- `zad_flutter/test/support/backend_walk.dart`, `backend_routes.dart`
- `.github/scripts/backend_check.sh`
