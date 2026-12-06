# ADS_COVERAGE: AI calls, ads and attempts (audit 2026-12-06)

Owner rule: one ad per AI request (wait ad `ZadAiWaitAd` while waiting, `ZadInlineAd` with the answer);
when attempts run out, a rewarded video (`AdOrPremiumActions` / `offerAdThenRetry` / `WatchAdButton`,
kinds chat|voice|scan, server `zad_ad_reward_grant`). Premium, kids mode and child accounts see none
(`adsAllowedProvider` in `shared/ads/application/ads_policy.dart`, read by every ad widget).
Not verified on a device: everything below is from reading code and running tests.

## Server quota (what is really metered)

- `zad-brain` `agent_turn` (chat, support, voice brain turns): `gate.ts` reserves an attempt
  (`zad_entitlement_consume` / `zad_charge_once`), refunds on failure. Premium: unlimited or monthly cap.
- `zad-core-intelligence` `meter.ts`: scan actions (`analyze_receipt|inventory_image|medicine_image|document_image|statement|glucose_meter`)
  take 2 scan attempts; `voice_agent` takes a voice attempt; everything else is rate-limited only (40/min, 800/day), no attempts.
- Not metered at all: `explain`, `rescue_plan`, `home_deals`, `deals_paid`, `deal_signal`, `booking_check`,
  `moment_event`, `wifi_gone` etc. in `zad-brain`. `rescue_plan` and `booking_check` use no model.

## Table

Ads rule: no ads for paid subscribers and none on the rescue plan; every widget reads `adsAllowedProvider` (also false in kids mode and for a child).

Legend: W = wait ad, I = inline ad with the answer, R = out-of-attempts rewarded path, S = server enforces attempts, P = premium skips ads.
P is true everywhere through the widgets above. "n/a" = the call is not attempt-metered, so there is nothing to run out of.

| Feature (file) | Server action | W | I | R | S | Note |
|---|---|---|---|---|---|---|
| Chat (`chat_screen`, `chat_controller`) | brain agent_turn | yes | yes | yes (host + inline) | yes | |
| Voice (`zad_voice_sheet`, `voice_input_controller`) | core voice_agent + brain | yes | yes | yes | yes | |
| Receipt scan (`receipt_scan_sheet`, `camera_screen`) | analyze_receipt | yes | yes (+native) | yes | yes | |
| Document scan (`document_scan_sheet`) | analyze_document_image | yes | no | yes | yes | no inline after the result (fields form; only the wait ad) |
| Photo scan (`photo_scan_sheet`) | analyze_inventory_image | yes | yes | yes | yes | wait ad while reading, inline ad inside the pick list after the answer |
| Pharmacy scan (`pharmacy_scan_row`) | analyze_medicine_image | yes | no | yes | yes | |
| Statement import (`statement_import_screen`, `statement_preview`) | analyze_statement | no | yes | yes | yes | |
| Glucose meter (`meter_scanner`) | analyze_glucose_meter | no | no | no | yes | no UI path hooks `offerAdThenRetry`; not reachable from a screen in this audit |
| Support assistant (`help_support_screen`) | brain agent_turn | no | yes | yes | yes | one inline ad after the reply, no wait ad |
| Chef step ask (`chef_step_ask`) | brain agent_turn | yes | yes | yes | yes | |
| Recipes list (`recipes_view`, `recipes_remote`) | meal_suggestions | yes | yes (+native) | n/a | no | rate limit only |
| Recipe detail (`recipe_detail_screen`) | core | yes | yes | n/a | no | owned by PR #1032 |
| Intelligence: explain cards (`intelligence_screen _Narrative`) | brain explain | FIXED (was no) | yes | n/a | no | |
| Intelligence: monthly report | monthly_expense_report | FIXED (was no) | yes | n/a | no | |
| Debt plan explain (`debts_tab`) | brain explain | FIXED (was no) | FIXED (was no) | n/a | no | |
| Debts live deals (`debts_tab`) | fetch_live_deals | FIXED (was no) | FIXED (was no) | n/a | no | |
| Deals (`deals_view`) | deals_paid | no | yes (+native) | n/a | no | |
| Home deals carousel (`home_deals_carousel`) | home_deals | no | no | n/a | no | no model per request; native in `home_screen` |
| Budget suggestion (`budget_world`, `category_budgets_store`) | behavior_analysis | no | yes | n/a | no | |
| Shopping smart fill (`shopping_list_view`) | core action | no | yes | n/a | no | wait ad skipped on purpose: only a button spinner, an ad next to the button risks accidental taps |
| Family chat @Zad question or task (`family_chat_tab`, `family_life_controller`) | family_assistant | yes | no | n/a | no | NEW 2026-12-06: wait ad as the last row of the chat list while `isZadThinking`; never over the composer buttons |
| Family goal suggestion (`family_tabs` goals tab) | family_goals_suggest | yes | no | n/a | no | NEW 2026-12-06: wait ad under the (disabled) suggest button while `isSuggesting`, at least 48dp clear of it |
| Family chore plan (`chore_planning`, `planChores`) | chore_plan | no | yes | n/a | no | no wait ad: the sheet opens only once the plan is back (no loading area), and it is a computation not a model call; the inline ad sits after the plan, clear of the apply button |
| Family life other calls (`family_life_remote`) | various | no | no | n/a | no | data calls; SOS and urgent family screens stay ad-free |
| Rescue plan (`rescue_card`, `rescue_plan_remote`) | brain rescue_plan | no | no | no | no | no model at all (reads `zad_budget_state`), not an AI request: no ad and no attempts, by design. Under `features/home`, not touched |
| Travel banner (`travel_banner`) | brain travel report | no | no | no | no | reporting a country, no AI answer |
| Nearby / POIs, prices, item images, alerts, places, booking guard, bank | various | no | no | n/a | no | background or data fetches, no AI answer shown; bank under `features/bank`, not touched |
| Brain lab / stock signals (staff) | brain_lab / stock_signals | no | no | n/a | no | staff screens |

## Ad unit config (release)

- Rewarded unit is hardcoded (`rewarded_ads.dart`). Debug and profile use Google test units for all five formats.
- In release, banner/native/interstitial/app-open units came only from `--dart-define` (GitHub secrets
  `ADMOB_INLINE_UNIT`, `ADMOB_NATIVE_UNIT`, `ADMOB_INTERSTITIAL_UNIT`, `ADMOB_APP_OPEN_UNIT`). An unset secret arrives as an
  empty define, and every placement treats an empty unit as "no ad" (`inlineAdUnit.isEmpty`, `nativeAdUnit.isEmpty`,
  `configured == false`). `ZadAiWaitAd` then falls back to the inline banner, which is also empty: so a release build without
  the secrets shows rewarded video only and no inline, native, wait, interstitial or app-open ads. This matches the owner's
  complaint. FIXED: `ZadEnv` getters fall back to the production ids (`ca-app-pub-4433736715872551/...`, from SESSION_LOG and
  HANDOFF_E25) when the define is empty. Unverified: that those ids are active in the AdMob console.
- `ads_sdk.dart` test device ids are never used in release. Consent form: unchanged.
- Interstitial pacer (`interstitial_pacer.dart`): none on first run or first 2 minutes of a run, 3 minutes apart (longer after
  strikes), 6 per hour, 5 minutes clear of a rewarded ad. App open: after 30 minutes away, 4 a day. These are intentional limits.
- Play policy kept: nothing over buttons, none in kids mode or for child accounts, none during a payment sheet (`play_hold.dart`).

## Server gap fixed

`zad_ad_reward_grant` did not check the plan: a Google-signed callback for a modified app's ad would credit a subscriber.
Migration `20261231300000_ad_grant_premium_refused.sql` refuses with `premium_no_ads` for a live paid tier
(`zad_tiers.ads_enabled = false`); free and lapsed plans still earn. Test `supabase/sql/tests/ad_grant_premium_refused_test.sql`
(fails if the check is removed; in the CI list).

## Remaining (not done)

- Text AI actions in `zad-core-intelligence` (explain, monthly report, meal suggestions, behavior analysis, chore plan, shopping fill,
  live deals) have no attempt quota, only rate limits. The owner's "attempts run out, then rewarded video" cannot apply to them
  until the server meters them; that is a product decision (it would need `zad_entitlement_consume` per action and an
  out-of-attempts path in each screen).
- Document, photo, pharmacy and statement scans lack one of the two ads (see table).
- Follow-up note for the PRs that own `features/home`, `app/shell`, `features/bank`, `recipe_detail_screen`: no gaps found
  beyond the table; the rescue card is deliberately ad-free (not an AI request).
