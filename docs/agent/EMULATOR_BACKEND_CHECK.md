# Emulator backend check (owner runbook)

Extra stage of the workflow **Emulator visual check**
(`.github/workflows/emulator-visual-check.yml`). It signs in with a QA account
against the real backend on the emulator and walks the main screens: Home, the
other tabs, pantry, pharmacy, chef, glucose, memory, settings, store (nearby,
offers, prices), notifications, profile, brain hub. It saves a screenshot per
screen and a pass/fail summary.

The first phase is **read only**: it opens pages and photographs them. The list of screens is `zad_flutter/test/support/backend_routes.dart`;
`zad_flutter/test/architecture/backend_routes_test.dart` fails the build if a
route name looks like a write. (The app itself still does what it does on
open, for example refreshing its own cache and recording presence. The chef
screen may ask the model for suggestions when it opens.)

## The button walk (phase two)

After the read-only walk, the same test, same sign-in, same script, presses the
buttons a customer would on every screen: each `backendRoutes` entry, each of
the 22 home-grid sections and each drawer entry, one per target
(`test/support/button_walk.dart`, `button_walk_screens.dart`). On each screen it
scrolls and presses the visible buttons, chips, tiles and tabs (max 25 per
screen, 18 minutes for the whole phase), and records per button:

- `OK` a page or sheet opened, a tab changed or the content changed;
- `DEAD` nothing changed after two settles;
- `ERROR` a Flutter error or exception (its type and first line only);
- `OVERFLOW` a RenderFlex overflow;
- `SKIPPED` it was not pressed (see the rule), with the reason.

Lines are `ZADBUTTON|status|screen|label|note`; DEAD, ERROR and every opened
sheet get a picture (`btn_<screen>_<n>.png`, at most 70). The script writes
`diag-backend/buttons.txt` and adds counts plus a table of the non-OK rows to
`summary.md`. It only reports: DEAD or ERROR never fails the job.

**Safety rule (the core).** It never presses anything that can write, buy,
send, delete, sign out, open the camera or mic, or leave the app.
`test/support/button_deny.dart` holds the deny list (Arabic and English: حفظ،
امسح، حذف، خصم، إرسال، اشتري، تأكيد، خروج، كاميرا، مايك، شارك، أمازون، شي إن،
save, delete, send, buy, pay, subscribe, confirm, sign out, camera, share,
amazon, shein, and more). Not pressed, reported SKIPPED: a label with a deny
word, a button with no label, a row holding a switch, checkbox, slider or text
field, the bottom bar (the mic orb), the header (except on Home), back/close,
and the look-only screens (brain hub, companion, chef, premium, games,
achievements, documents). Whatever a press opens (sheet, dialog, drawer) is
photographed and closed from outside, nothing inside it is pressed. No text is
ever typed. `test/architecture/button_walk_safety_test.dart` fails the build if
the list loses a key word. Extend the deny list when a new write button
appears; never shorten it.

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
  `results.txt` (`ZADBACKEND|PASS|name` or `ZADBACKEND|FAIL|name|reason`),
  `buttons.txt` (the `ZADBUTTON` lines). The
  summary is also on the run page. The stage is `continue-on-error`, so a
  failing screen never turns the offline visual check red; read the summary.

## Files

- `zad_flutter/integration_test/backend_check_test.dart` (sign in, walk, print results)
- `zad_flutter/test/support/backend_walk.dart`, `backend_routes.dart`
- `zad_flutter/test/support/button_walk.dart`, `button_walk_screens.dart`, `button_deny.dart`
- `.github/scripts/backend_check.sh`
