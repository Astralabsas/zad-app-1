# ADS_POLICY: where ads go and how often (2026-12-06)

Owner brief: show the maximum number of ads, in an engineered way that does not annoy the customer, over
every feature. Not rewarded video alone, and not on long waits or app entry alone. This file is the one plan;
`ADS_COVERAGE.md` is the audit it came from. Not verified on a device: everything here is from code and tests.

## Hard rules (Play policy and the owner's own)

1. No ads for paid subscribers and none on the rescue plan. No ad when `adsAllowedProvider` is false: signed out, child account, kids mode, paid plan. Every widget reads it.
   Server side: `zad_ad_reward_grant` refuses a child (`kids_no_ads`) and a subscriber (`premium_no_ads`).
2. Every ad is labelled: inline banner carries «إعلان», native and rewarded carry Google's own badge.
3. Never over a button, never within 48dp of one: ads sit after the answer or between sections, and a
   `SizedBox` of at least `xxl + lg` separates a banner from the button below it (period report, chore plan).
   Never inside a card or over a list item. Never while the customer types (no ad above or inside a text field
   that is already focused; document scan puts it above the fields, not between them).
4. Never block a core flow: an ad that does not load takes no room; a full-screen ad never blocks saving a record.
5. Full-screen ads (interstitial, app-open, rewarded) hold off while a payment sheet or a game is up
   (`playHoldProvider`), and the pacer keeps 5 minutes clear after a rewarded ad.
6. Debug and profile builds use Google test units only. Release uses the units in `ZadEnv` (secret, else the production ids).

## Formats and caps

| Format | Widget / code | Cap |
|---|---|---|
| Native in-list | `withAdAfter(i, item)` / `withNativeAds(items)` / `ZadNativeAd` (`ad_slots.dart`, `native_ad.dart`) | after item 3, then every 6th (`nativeAdAfter`); never two in view at once |
| Inline with the answer | `ZadInlineAd`, `ZadPageEndAd` | one per answer or page, keyed to the request so each new answer gets a fresh one |
| Wait ad | `ZadAiWaitAd` | none under 1.5 s (`nativeAfter`), then one native (medium) else the inline banner; never full screen |
| Interstitial | `Interstitials.atBreak(InterstitialBreak.*)` | natural breaks only: task finished, result shown. None on first run or first 2 min of a run, 3 min apart (x2 per strike up to 24), 6 per hour, 5 min after a rewarded ad |
| App open | `AppOpen` | cold start or resume after 30 min or more away, 4 per day, not first run, not on a paid plan, 4 s load deadline |
| Rewarded video | `AdOrPremiumActions`, `offerAdThenRetry`, `WatchAdButton`, `OutOfAttemptsHost` | when attempts run out, and as an optional «شاهد وخد» on metered features; server grants through `admob-ssv` -> `zad_ad_reward_grant`, 60 s apart, scan ads stop at 15 photos a day |

Ad kinds (`AdKind`): chat (5 messages), voice (1), scan (1), text (10 text AI requests).

## Placement table

W = wait ad, I = inline with the answer, N = native in list, E = end-of-page inline, B = interstitial break, R = rewarded path.

| Surface (file) | Format | Status |
|---|---|---|
| Chat, voice, chef step ask | W + I + R | existed |
| Support assistant (`help_support_screen`) | I after the reply + R (no wait ad) | existed |
| Intelligence chat card (`intelligence_chat_card`) | W + I | existed |
| Receipt scan | W + I + native + B (`scanSaved`) + R | existed |
| Photo scan (`photo_scan_sheet`) | W (while reading) + I (inside the pick list, after the answer) + R | NEW (W, I) |
| Document scan (`document_scan_sheet`) | W + I (under the hero, above the fields) + R | NEW (I) |
| Statement import (`statement_import_screen`, `statement_preview`) | W (while reading) + I + R | NEW (W) |
| Glucose meter photo (`glucose_screen`) | R: out of attempts opens the sheet, the same photo is read once more | NEW |
| Intelligence screen: explain, monthly report | W + I + B (`aiReport`) | existed (#1034) |
| Period report (`period_report_screen`) | E (clear of the share button) + B (`reportExport`) | NEW (E) |
| Brain hub list (`brain_hub_screen`) | N | NEW |
| Brain memory «زاد عارف عني إيه» (`memory_screen`) | E at the very end (the page is full of forget buttons) | NEW |
| Brain track record, brain health, guard events | E / N | NEW |
| Agent action log (`agent_action_log_screen`) | none: every card has an undo button | by design |
| My Places «أماكني» (`my_places_screen`) | N between sections + E | NEW |
| Nearby stores (`nearby_view`) | N between supermarkets and pharmacies + E + B (`nearbyFound`) | NEW (N, E) |
| Deals page (`deals_view`) | N + E | existed |
| Home deals carousel (`home_deals_carousel`) | none of its own: native lives in `home_screen` | owned by #1031 |
| Family chore plan sheet (`chore_planning`) | I after the plan, clear of the apply button (no W: the sheet opens only when the plan is back) | NEW |
| Family chat @Zad answer (`family_chat_tab`) | W as the last list row while it answers | NEW 2026-12-06 |
| Family goal suggestion (`family_tabs`) | W under the disabled suggest button, 48dp clear | NEW 2026-12-06 |
| Shopping smart fill (`shopping_list_view`) | I under the suggestions, never beside the button + B (`shoppingDone`) | existed |
| Tasbiha family and challenges lists | N | NEW |
| Notification centre | N | existed |
| Recipes list and detail | W + I + N | existed (detail owned by #1032) |
| Pharmacy scan and radar | per #1033 | not touched |

Deliberately ad-free: the rescue card (not an AI request), the pet and companion screens, anything in kids mode,
the payment and permission dialogs, the glucose danger screen (health safety), the prayer screens.

## Text AI attempts (server)

The audit found the text AI actions only rate-limited, so «attempts run out -> rewarded video» could not apply.
Now (`20261231500000_text_ai_allowance.sql`, `zad-core-intelligence/meter.ts`):

- Metered actions (they call a model): `meal_suggestions`, `recipe_details`, `grocery_suggestions` (shopping fill),
  `spending_insights`, `behavior_analysis`, `family_analysis`, `monthly_expense_report`, `auto_suggest`,
  `family_goals_suggest`, `fetch_live_deals`. Not metered: `chore_plan` (no model, a computation),
  `store_deals*`, `nearby_pois`, prices.
- Free: 40 per UTC day per account (`FREE_TEXT_PER_DAY`, `zad_text_ai_take`). After that `text_bonus`, topped up by a
  rewarded ad of kind `text` (10 per ad, same SSV path and 60 s spacing as chat). Premium (live paid tier,
  `zad_tiers.ads_enabled = false`): unlimited, nothing counted.
- A call that errors or comes back empty gives its request back (`zad_text_ai_refund`).
- Over the limit: HTTP 402 `no_text_attempts`. The app (`invokeEdge` -> `onTextAttemptsRefused` -> `OutOfAttemptsHost`) opens
  the existing out-of-attempts sheet for `AdKind.text`; the screen's own retry sends the request again after the reward.
- `explain` and `deals_paid` live in `zad-brain`, not in core, so they are still only rate-limited (follow-up: a gate
  there needs `agent_turn`-style ledger handling).

## Verified by reading code and tests (not on a device)

- App open: `AppOpen` runs on a cold start (a microtask in `ZadApp.initState`) and on resume. Tested with a fake SDK in
  `test/shared/ads/app_open_test.dart` (first run none, 5 h away one, 10 min none, 4 per day, game on screen none,
  kids and paid none). Real risk is outside the code: the release build needs the app-open unit active in AdMob.
- Interstitial pacer and breaks: `interstitial_pacer_test.dart`, `interstitials_test.dart` (fake SDK).
- Wait ad: `ai_wait_ad_test.dart`. Slots: `ad_slots_test.dart`. Text quota refusal: `edge_client_test.dart`, `meter_test.ts`,
  `text_ai_allowance_test.sql` (mutation-checked).

## Hooks for the PRs that own other files

- `features/home` (#1031): the home deals carousel and the home screen already carry a native ad; if the home shell wants
  an end-of-page banner, use `ZadPageEndAd()` after the last section, at least 48dp from the last button.
- `recipe_detail_screen` (#1032): it calls `recipe_details`, now metered. A 402 `no_text_attempts` opens the sheet through
  `invokeEdge` with no change needed; if it catches the error and shows its own snack, show nothing extra.
- `features/bank`: no AI answer shown; none needed.
- Pharmacy (#1033): its scans are `scan` kind, unchanged.

## What needs a device or the AdMob console

- Fill rate and the real units: confirm in the AdMob console that the production banner, native, interstitial,
  app-open and rewarded units are active and that `ADMOB_*` secrets match (the code falls back to the production ids).
- A new rewarded-ad custom-data kind `text` is accepted by `admob-ssv`; the SSV callback URL needs no change.
- Look at every new placement on a phone: spacing from buttons, layout shift when an ad loads, RTL.
- Consent form (UMP) for the EEA: configure the message in AdMob Privacy and messaging.
