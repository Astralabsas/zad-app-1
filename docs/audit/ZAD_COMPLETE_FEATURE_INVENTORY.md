# ZAD - Complete Feature Inventory

Audit date: 2026-12-12. Method: read-only code reading plus pre-extracted live production metadata (260 relations, 733 functions, 68 cron jobs). Nothing was built, run or queried. **"WORKING" means wired end to end in code, not proven at runtime.**

Tree audited: branch `fix/product-images-personalized`, which has uncommitted changes (ads reward fallback, two new migrations, product images). Production may differ.

## 0. How to read

Status: WORKING, INCOMPLETE, DISCONNECTED, FLAGGED-OFF (env flag named; the live secret value is NEEDS-VERIFICATION), BROKEN, NEEDS-VERIFICATION.

Access: **Own** = any signed-in adult on their own data; **Adm** = family admin (`family_members.role='admin'`); **Child** = child role; **Anon** = no account; **Op** = product operator (Telegram admin chat / `dashboard_admins`).

A child (or manual kids mode) gets `KidsShell` instead of the whole app (`zad_flutter/lib/app/zad_shell.dart:441`, `shared/kids/application/kids_mode_controller.dart:140`); it opens only games and tasbiha, plus a PIN exit (`features/kids/presentation/`). PIN is client-side friction only. Child rules in chat are enforced server side by `CHILD_BLOCKED_TOOLS` (`supabase/functions/zad-brain/validators.ts:1511`), with gaps (see AI map).

Common write path ("the door"): Flutter -> `zad_commit_my_intent` (`core/data/commit_my_intent.dart`, offline via `core/data/sync/outbox.dart` + `app/wiring/outbox_senders.dart`) or edge -> `zad_commit_intent` -> `zad_intent_<domain>` -> domain table + `zad_events`.

## 1. Routes and entry points

There is no URL router in use. `go_router` is declared in `zad_flutter/pubspec.yaml` but not imported in `lib/`. Navigation is `Navigator` + the `ZadScreens` slot table (`shared/navigation/zad_screens.dart`, bound in `app/wiring/screens_wiring.dart`) and `zadSections` (`features/home/presentation/sections_grid.dart:136`).

| Stage / route | Screen | Access | Status |
|---|---|---|---|
| Signed out | SplashMoment -> IntroScreen -> LoginScreen (`app/auth_gate.dart`) | Anon | WORKING |
| First run | IntroduceYourselfScreen, MarketSelectionScreen, FirstStepsScreen (`app/auth_gate.dart`) | Own | WORKING |
| Shell tabs | home, money, inventory (household), family (`app/zad_shell.dart`) | Own | WORKING |
| Child | KidsShell | Child | WORKING |
| Sections grid | inventory, shopping, appointments, prayer, places, family, budget, subscriptions, pharmacy, tasbiha, maintenance, documents, companion, assistant, notifications, statement, premium, profile, prices, offers, achievements, games | Own | WORKING (entries); per-feature status below |
| Deep links | pet, deals, rewards, invite (`app/link/app_link.dart`, `zad_shell.dart:_openAppLink`) | Own (ignored in kids mode) | WORKING |
| Share intake | `app/share/share_intake.dart`, `share_router.dart` | Own | WORKING |
| BrainHealthScreen | `ZadScreens.showBrainHealth` is assigned (`screens_wiring.dart:109`) and never called | - | DISCONNECTED |
| MemoryGraphScreen | `showMemoryGraph` (`features/brain/presentation/memory_graph_screen.dart:42`) has no caller | - | DISCONNECTED |
| Orphan widgets (no file imports them) | `features/home/presentation/home_amazon_row.dart`, `home_quick_cards.dart`, `features/bank/presentation/bank_access_card.dart`, `features/household/presentation/household_world_scene.dart` | - | DISCONNECTED |

## 2. Features by domain (all `lib/features` and `lib/shared` folders)

### 2.1 Account, onboarding, settings

| Feature (folders) | Purpose | Access | Backend / tables | Status, limits |
|---|---|---|---|---|
| Auth, consent, terms, password recovery (`features/auth`, `shared/auth`, `shared/legal`, `shared/session`) | Sign up/in, recovery, account language | Anon, Own | Supabase Auth; `auth.users` metadata; `zad_users` | WORKING |
| Onboarding and tour (`features/onboarding`, `shared/onboarding`) | Intro, "introduce yourself", household people, traits, first steps | Own | `zad_commit_my_intent` (`household.person_added`, `trait.set`), `zad_customer_profile`, `zad_household_members`; AI cold-start asks `zad_cold_start_asks` | WORKING |
| Market / region (`features/market`, `shared/market`) | Country, currency, time zone | Own | intent `settings.market_set`; `zad_users`, `zad_market_presets` | WORKING |
| Profile (`features/profile`, `shared/profile`) | Name, avatar, consumption pattern, automation diagnostics, privacy | Own | `zad_users` (direct update `shared/profile/application/profile_controller.dart:142,187`), bucket `avatars` | WORKING |
| Settings (`features/settings`, `shared/settings`) | Monthly limit/balance, notification switches, privacy options | Own | intents `money.limit_set`, `settings.*`; `zad_users`, `zad_notification_switches` | WORKING |
| Account export / deletion (`app/account_restore.dart`; edge `delete-account`, `account-storage-purge`) | Data export, deferred delete with restore | Own; cron | `zad_export_my_data`, `zad_cancel_account_deletion`, cron `account-purge-daily`, `account-storage-purge-daily`; `zad_account_deletions`, `zad_deletion_audit` | WORKING (runtime NEEDS-VERIFICATION) |
| Private space + cycle tracking (`features/private_space`) | On-device encrypted entries | Own adult only; hidden from child/kids | `zad_private_rows` (XChaCha20, direct write by design), local reminder | WORKING; no biometrics or named sharing (AGENTS_CONTEXT.md, private space section) |

### 2.2 Money

| Feature | Purpose | Access | Backend / tables | AI | Status, limits |
|---|---|---|---|---|---|
| Home balance + budget (`features/budget`, `shared/budget`, `shared/day_close`, `core/money`, `core/period`) | Balance, safe daily spend, category caps, day close | Own | `zad_budget_state`, `zad_cash_balance`, `zad_close_day`; `zad_category_budgets`, `zad_user_budget`, `zad_day_closes` | `behavior_analysis` suggestion (`shared/budget/data/category_budgets_store.dart:194`) | WORKING |
| Transactions (`features/transactions`, `shared/transactions`) | Add/edit/delete, quick and cash expense | Own | intents `money.*` via Outbox; `zad_transactions`, `zad_trash` | chat tools | WORKING |
| Bank/SMS notification capture (`features/bank`, `shared/bank`, `packages/zad_bank_listener`) | Read bank and offer app notifications, propose transactions, background delivery by device key | Own; reading disabled for child (`child_reading_gate.dart`) | edge `zad-brain` `notification_ingest` -> `zad_notification_ingest_events`, `zad_transaction_proposals`, `zad_bank_formats`, `zad_device_keys`; `zad_resolve_transaction_proposal` | yes (routine model, not charged) | WORKING in code; device behaviour NEEDS-VERIFICATION |
| Proposals (`features/proposals`, `shared/proposals`) | Accept/reject bank-derived drafts | Own | `zad_resolve_transaction_proposal`; cron `zad-expire-stale-transaction-proposals` | - | WORKING |
| Statement import (`features/statement`) | Parse a bank statement file/photo | Own | `zad-core-intelligence` `analyze_statement` | vision lanes (never free pool) | WORKING |
| Debts (`features/debts`) | Debt list, live deals strip | Own | intents `debt.*`; `zad_debts`; `fetch_live_deals` | yes | WORKING |
| Obligations (`features/obligations`) | Recurring commitments | Own | intents `obligation.*`; `zad_obligations`; triggers from subscriptions | - | WORKING |
| Subscriptions (`features/subscriptions`, `shared/subscriptions`) | Renewals, BNPL | Own | intents `subscription.*`; `zad_subscriptions`; cron `telegram-subscription-alerts-daily` | - | WORKING; `detect_subscriptions` edge action has no caller |
| Savings, sinking funds, challenges (`features/savings`, `goals`, `shared/goals`, `shared/modes`, `features/modes`) | Family savings, funds, life goals, broke mode, savings challenge | Own; family writes Adm | `family_financial_challenges`, `sinking_funds`, `agent_goals`, `zad_savings_challenges`, `zad_broke_mode`; `zad_seed_life_goal`; family intents | chat tools | WORKING |
| Intelligence, reports, PDF export (`features/intelligence`, `features/insights`, `shared/insights`, `shared/pdf`, `shared/trip`) | Charts, period/monthly report, insight and question cards, trip summary | Own | `monthly_expense_report`; `zad_insights`, `zad_mark_insight_seen` | yes | WORKING |
| Prices (`features/prices`, `shared/prices`, `shared/crowd`) | Price history, crowd prices, live market ticker | Own (crowd opt-in) | `zad_report_price`, `zad_cheapest_prices`, `zad_price_leaderboard`, `zad_set_crowd_sharing`; `zad_price_reports`, `zad_crowd_price_index`, `price_index`; `fetch_live_market_prices`; `zad-fx-refresh` -> `zad_fx_rates` | ticker | WORKING |

### 2.3 Household

| Feature | Purpose | Access | Backend / tables | Status, limits |
|---|---|---|---|---|
| Pantry (`features/inventory`, `shared/inventory`, `features/household`) | Stock, check-ins, run-out forecast, merge duplicates, barcode | Own/family household | intents `inventory.*`; `zad_record_observation`, `zad_pantry_learning`, `zad_product_merge`, `zad_pantry_bet_answer`; `zad_inventory`, `zad_consumption`, `zad_forecasts`; cron `forecasts-daily`, `pantry-accuracy-weekly` | WORKING; calibrated TSB FLAGGED-OFF (`ZAD_CALIBRATED_TSB`) |
| Shopping list | Single "what to buy" list, allergy flags | Own/family | intents `shopping.*`; `zad_shopping_list`; `shopping_allergy_flags`, `grocery_suggestions`, `estimate_price` | WORKING |
| Recipes / chef (`features/recipes`) | Suggestions, cook-along, ratings, chef journey | Own | `meal_suggestions`, `recipe_details`, `dish_image`; `zad_recipe_feedback`, `zad_chef_served`, `ai_response_cache`, `zad_recipes`; cron `social-recipes-daily` | WORKING |
| Receipt / fridge / document camera (`features/scan`, `shared/scan`, `shared/documents`) | OCR to intents, receipt-bank de-duplication | Own | `analyze_receipt`, `analyze_inventory_image`, `analyze_document_image`; `zad_record_purchase`, `zad_receipt_bank_candidates` | WORKING; metered/charged in `zad-core-intelligence/meter.ts` |
| Pharmacy (`features/pharmacy`, `shared/pharmacy`) | Medicines, doses, snooze, family pharmacy, medicine/prescription scan, price lookup, radar | Own; family sharing consent; scan refused for child | intents `pharmacy.*`; `zad_log_pharmacy_dose_atomic`, `zad_pharmacy_restock`, `zad_set_medicine_scan_consent`; `zad_pharmacy_items/doses`, `zad_pharmacy_signals`, `zad_saved_prescriptions`; edge `identify_medicine_image`, `analyze_prescription_image`, `medicine_price_lookup`, `pharmacy_radar`, `zad-pharmacy-shortage` | WORKING; pharmacy chain list empty until probed (`PHARMACY_CHAINS`, AGENTS_CONTEXT.md) |
| Glucose and health context (`features/glucose`, `shared/glucose`) | Readings, insulin, danger screen, care circle, reports | Own; named viewers | intent domain health; `zad_glucose_*`, `zad_insulin_*`, `zad_health_context`; cron `glucose-alerts-minutely` | WORKING; no diagnosis/dosing by rule (`_shared/or/glucoseGuard.ts`) |
| Appointments (`features/appointments`) | Appointments, booking conflict guard | Own | intents `appointment.*`; `zad_appointments`; `booking_check`; cron `reminders-minutely` | WORKING |
| Maintenance, cars, technicians (`features/maintenance`, `shared/household`) | Home/car maintenance, home emergency | Own | intents `maintenance.*`; `zad_maintenance_items`, `zad_trusted_technicians` (direct write), `zad_my_cars` | WORKING |
| Documents (`features/documents`) | Expiry tracking | Own | intents `document.*`; `zad_documents` | WORKING (dates only) |
| Places, geofencing, commute (`features/places`, `shared/places`, `packages/zad_geofence`) | My places, street alerts, place reminders, presence | Own; child zones only with build flag | `place_event`, `moment_event`, `commute_summary`; `zad_place_visits`, `zad_place_reminders` (direct write); cron `place-visits-retention` | WORKING; children's zones FLAGGED-OFF (`ENABLE_KIDS_GEOFENCING` dart-define, `core/env/zad_env.dart:118`) |
| Presence, sleep window (`shared/presence`, `shared/sleep`) | Who is home, sleep sync, urgent relay | Adult opt-in | `zad_presence_view`, `zad_set_sleep_window`, `zad_urgent_relay_set`; `zad_home_presence`, `zad_sleep_windows` | WORKING; NEEDS-VERIFICATION on device |
| Prayer and Ramadan (`features/prayer`, `shared/prayer`) | Prayer times, fasting hold on alerts, family suhoor | Own | on-device `adhan_dart`; `zad_set_alert_hold`, `family_suhoor`, `zad_suhoor_fit` | WORKING |
| Seasons and occasions (`shared/seasons`, `shared/campaigns`) | Seasonal theme, campaigns banner | Own | `app_campaigns`, `seasonal_events` | WORKING |

### 2.4 Family

| Capability | Access | Backend / tables | Status |
|---|---|---|---|
| Create/join, invite codes, roster, profiles, scores (`features/family`, `shared/family`) | Own; rotate code Adm | `zad_create_family`, `zad_join_family`, `zad_rotate_family_invite_code`, `zad_view_family_member_scores`; `family_groups/members/pending_invites` | WORKING |
| Family chat: text, voice, files, polls, receipts, typing | All members (minor rules in RPC) | `chat_messages` (direct insert), `zad_family_chat_state/mark`, bucket `family-chat`, `family_message_push` | WORKING (4 s polling) |
| Chores, chore planning, timetable | Adm assigns; member responds | `zad_apply_chore_plan`, `zad_complete_chore`, `zad_set_school_slot`; `chore_plan` edge | WORKING |
| Allowance, purchase requests, purchase pause, spend limits | Adm / Child requests | `zad_send_allowance`, `zad_decide_purchase_request`, `zad_set_purchase_pause` | WORKING |
| Sharing consents (location, spend, meds) | each owner | `zad_family_request_share/answer/revoke`; `zad_family_shares` | WORKING |
| Linked homes, custody schedule, temporary delegation | Adm both homes | `zad_home_links`, `zad_custody_view`; family intents | INCOMPLETE: "who is responsible now" (`zad_custody_at`) is not wired to notifications or escalation (AGENTS_CONTEXT.md custody rows) |
| Parent weekly digest | Adm | `parent-digest` cron -> `zad_parent_digests` -> `parent_digest_remote.dart` | WORKING |
| Morning digest per member | members | cron `family-morning-digest` -> `zad_family_digest_log` -> `morning_digest_card.dart` | FLAGGED-OFF (`ZAD_FAMILY_DIGEST`) |
| Kids mode (`features/kids`, `shared/kids`) | Child / manual | client PIN | WORKING |
| Tasbiha + family challenges (`features/tasbiha`, `shared/tasbiha`) | All incl. Child | `family_tasbiha*`, `tasbiha_challenge_progress` | WORKING |
| SOS | members | `zad_sos_ack`; `zad_sos_acks`; minutely enqueue | WORKING; NEEDS-VERIFICATION |

### 2.5 AI surfaces, companion, commerce, support

| Feature | Access | Backend | Status |
|---|---|---|---|
| Chat assistant (`features/chat`, `shared/chat`) | Own | `zad-brain` `agent_turn[_stream]`, `agent_confirm` | WORKING (see AI map) |
| Voice (`features/voice`, `shared/voice`, `shared/sound`) | Own | `voice_agent` (transcribe), `voice_synthesize`; record/audioplayers | WORKING; audio quality NEEDS-VERIFICATION |
| Brain hub: memory, what I learned, knowledge map, lab, staff, track record, stock signals, guard events, action log with undo (`features/brain`, `shared/brain`) | Own | `zad_memory*`, `zad_what_i_learned`, `zad_view_brain_week`, `brain_lab`, `stock_signals`, `zad_agent_messages`, `zad_guard_events`, `zad_agent_undo` | WORKING except BrainHealth and MemoryGraph (section 1) |
| Home dashboard (`features/home`, `shared/worlds`, `shared/navigation`, `shared/mascot`, `shared/orb`) | Own | `zad_home_state`, `home_deals`, `rescue_plan`, `shein_picks`, occasion/travel/check-in cards | WORKING |
| Companion pet + games, rewards (`features/companion`, `shared/companion`, `features/achievements`) | Own, Child (games) | `zad_companion_*`, `zad_game_reward`, `zad_companion_ledger`; cron `pet-calls-hourly`, `energy-settle-5min` | WORKING; `ZAD_BANDIT_TONE` FLAGGED-OFF |
| Ads and quota (`shared/ads`, `shared/quota`) | Own | Google Mobile Ads; `admob-ssv` -> `zad_ad_reward_grant`; `zad_entitlements`, `zad_ad_grants` | WORKING (SSV). 5 s client fallback (uncommitted) is BROKEN as written: see section 6 |
| Paywall / billing (`features/paywall`, `shared/billing`, `shared/purchases`) | Own | Play `in_app_purchase` -> `verify-purchase`; `zad-billing-webhook` (RTDN) | WORKING; Play configuration NEEDS-VERIFICATION |
| Offers, nearby, affiliate (`features/offers`, `nearby`, `affiliate`, `shared/affiliate`, `shared/nearby`) | Own (no purchase nudges in child chat) | `zad_coupons`, `zad_deals`, `zad_affiliate_offers`, `affiliate_products/clicks`; `home_deals`, `deal_signal`, `deals_paid`, `nearby_pois`, `amazon-creators-search` | WORKING |
| Notification center and reads (`features/notifications`, `notification_reads`, `alerts`, `shared/notifications`, `shared/alerts`) | Own | `app_notifications`, `zad_notification_reads`, `zad_register_fcm_token`, local reminders | WORKING; delivery NEEDS-VERIFICATION |
| Telegram binding (`features/telegram`) | Own | `telegram_bindings`, `zad_redeem_telegram_code` | WORKING |
| Support (`features/support`, `shared/support`) | Own; Op replies | edge `zad-support` -> `zad_support_tickets` + email (Resend); assistant and live handoff via `zad-brain`, `zad_support_my_*` | WORKING; default mail sender only reaches the provider account owner unless a verified sender is configured (`zad-support/index.ts` header) |

`lib/core`: design system, l10n (ar, ar_SA, en, tr), env, offline store (`hive_ce`) and Outbox, crash log + Sentry, generated view models. No business feature of its own.

## 3. All edge functions (24)

| Function | Trigger / auth | Consumer | Status |
|---|---|---|---|
| zad-brain | JWT, device key, or cron secret per action (`verify_jwt=false`) | app, bot, cron, DB triggers | WORKING |
| zad-core-intelligence | `verify_jwt=true` (anon key passes) | app, brain, bot | WORKING; auth gap (section 6) |
| zad-telegram-bot | Telegram webhook + `?job=` secrets | Telegram, cron | WORKING |
| zad-support | user JWT | app | WORKING |
| verify-purchase | user JWT | app | WORKING |
| zad-billing-webhook | RTDN secret | Google Play | NEEDS-VERIFICATION (external config) |
| admob-ssv | AdMob signature | AdMob | NEEDS-VERIFICATION (console URL) |
| delete-account | user JWT | app (`shared/profile/application/profile_controller.dart:222`) -> `zad_request_account_deletion` (14-day deferred) | WORKING |
| account-storage-purge | cron secret | cron | WORKING |
| amazon-creators-search | user JWT checked in code | app (match_product, recommendations) | WORKING |
| get-user-deals | user JWT | no caller in app, functions or website | DISCONNECTED |
| parent-digest | cron secret | weekly cron | WORKING |
| update-behavior-profile | cron secret | daily cron | WORKING; pages users with limit 500 (`index.ts:95`) NEEDS-VERIFICATION |
| zad-fx-refresh | cron secret | daily cron | WORKING |
| zad-pharmacy-shortage | cron secret | daily cron | WORKING |
| zad-restock-alerts | cron secret | daily cron | WORKING |
| zad-trend-surge | cron secret | daily cron | WORKING; aggregate only, never recommends a buy by itself |
| zad-trending-pages | cron secret | weekly cron in repo, absent from the live cron export | FLAGGED-OFF (`ZAD_TRENDING_SCRAPE`) |
| sync-dcm-offers | cron secret | weekly cron | WORKING (provider keys NEEDS-VERIFICATION) |
| sync-admitad-offers | secret | no cron; manual only | INCOMPLETE |
| affiliate-price-refresh | user JWT | no cron, no app caller (CI/manual only) | INCOMPLETE |
| shein-link-converter | service role bearer | `scripts/shein_import.py` (manual) | INCOMPLETE (manual pipeline) |

That is 22 function folders with an `index.ts`; `_shared` and `_schema` (libraries and contract tests) make up the 24 entries under `supabase/functions/`.

## 4. Background jobs (68 cron jobs, live metadata; command text in the export is truncated)

| Group | Jobs |
|---|---|
| Brain (HTTP to zad-brain) | agent-proactive-scan-hourly, agent-tasks-processor (5 min), nightly-dream-reflection, brain-daily-analysis, home-state-refresh, voice-moments-processor, reminders-minutely, glucose-alerts-minutely, bank-eval-nightly, eval-nightly, fuel-price-monthly, family-morning-digest, twin-forecast-measure, instagram-token-daily, trends-week, social-recipes-daily |
| Deal collection (zad-brain) | deals-search-weekly, deals-search-weekly-more, deals-youtube-weekly, deals-flyers-daily, deals-tiktok-daily, deals-instagram-weekly, deals-season-digest; plus SQL deals-daily |
| Telegram bot jobs | telegram-checkin-daily, telegram-subscription-alerts-daily, telegram-retry-failed, community-prices-daily, flyer-health-daily, search-health-daily, ops-alert-15min, forecast-report-weekly |
| Other functions | parent-digest-weekly, zad-fx-refresh-daily, update-behavior-profile-daily, zad-restock-alerts-daily, zad-pharmacy-shortage-daily, zad-trend-surge-daily, dcm-sync-weekly, account-storage-purge-daily, (a trending-pages cron is defined in migration `20261231820000` but is not in the live export) |
| SQL-only health/ops | brain-health-watchdog, health-daily, loop-guard-daily, guardian-outcomes-daily, founder-weekly, founder-watch |
| SQL-only enqueue | memory-checks, pet-calls-hourly, monthly-story, habit-trials, ignored-days-hourly, rain-soon-hourly, forecasts-daily, forecast-ledger-weekly, pantry-accuracy-weekly, restock-ingest-deals, energy-settle-5min, family-polls-close-due, zad-moments-housekeeping, support-handoff-idle |
| SQL-only retention | zad-memory-prune-weekly, zad-expire-stale-transaction-proposals, place-visits-retention, product-events-retention, cron-history-prune-daily, request-charges-clean, trash-purge-daily, account-purge-daily |

(The live export holds 68 entries; the grouped names above are the ones readable from it. Whether each run succeeds is NEEDS-VERIFICATION.)

## 5. Automations, notifications, integrations, admin, native, website

**Automations (DB triggers, 132):** subscription bills to obligations, home-state dirty marking, chat message push and attachment guard, budget alerts to Telegram, member defaults, goal progress from `agent_tasks`. Realtime publication covers 20 tables including `zad_transactions`, `chat_messages`, `family_chores`.

**Notification channels:**

| Channel | Source | Status |
|---|---|---|
| FCM push | `zad-brain/push.ts`, `familyPush.ts`; tokens `zad_fcm_tokens`; secret `FIREBASE_SERVICE_ACCOUNT` | WORKING; NEEDS-VERIFICATION |
| Local scheduled | `shared/alerts/application/local_reminders.dart`, `flutter_local_notifications`, boot receiver | WORKING |
| Telegram | bot jobs, `pushToTelegram`, voice notes (`voiceAlert.ts`) | WORKING |
| In-app | `app_notifications`, `zad_insights`, `zad_bot_notification_push` | WORKING |
| Native alarm via FCM data | `zad-brain/nativeAlarm.ts` | FLAGGED-OFF (`ZAD_NATIVE_ALARM`; no Android receiver per ENGINE_REFERENCE) |
| Weather alerts | `zad-brain/weatherDrift.ts` | FLAGGED-OFF (`ZAD_WEATHER_ALERTS`) |

**External integrations (names only):** Gemini, Groq, Azure speech, ElevenLabs (env present), Google CSE/Places, Brave, Tavily, LocationIQ, OpenStreetMap, YouTube, Instagram Graph, Apify, Pexels, Unsplash, exchange-rate API, Amazon Associates, SHEIN, DCM, Admitad, Google Play (billing + RTDN), AdMob, Firebase, Telegram, Resend, Sentry, Open-Meteo. Key availability is NEEDS-VERIFICATION.

**Admin / operator functions:** Telegram admin chat (support replies, close, `/support`, `/extend`, flyer upload) gated by `ZAD_ADMIN_CHAT_ID` (`zad-telegram-bot/index.ts:1240-1270`); ops/search-health/forecast/founder reports; `zad_set_kill_switch` (no caller); core actions `admin_recent_activity` and `seasonal_forecast` gated by `dashboard_admins` with no dashboard in this repo (DISCONNECTED); `model_probe`, `provider_health` (service role, called by CI).

**Android native:** `MainActivity.kt` channels `zad/link`, `zad/amazon_app`, `zad/share`, `zad/ringtone`, `zad/pet_sound`, `zad/app`, `zad/battery`, `zad/travel`; home-screen balance widget `ZadBalanceWidget.kt` fed by `features/home/data/home_widget_sync.dart`; `zad_bank_listener` (notification listener service, watchdog, background delivery, captured store, choice of apps); `zad_geofence` (fences, receiver, presence worker). Status WORKING in code; NEEDS-VERIFICATION on devices and vendors' battery policies. No iOS project.

**website/:** Next.js one-page marketing site (`app/page.tsx`, `components/*`, `lib/links.ts`); Play link live, App Store link null (renders "coming soon"). No backend calls, no dashboard. Which deployment serves it and the privacy page is NEEDS-VERIFICATION.

## 6. Known defects, gaps and risks found

1. **BROKEN (uncommitted):** duplicate migration versions. `supabase/migrations/20261209000100_ad_reward_fallback.sql` collides with `20261209000100_spend_patterns.sql`, and `20261209000200_fix_telegram_budget_rtl_currency.sql` with `20261209000200_member_tastes.sql`. CI runs `supabase db push --include-all` (`.github/workflows/edge-functions.yml:627`); the new files would fail or be treated as already applied.
2. **Security (uncommitted):** `ad_reward_fallback` (`zad-brain/index.ts:5443-5461`) lets any signed-in user request an ad credit with no proof an ad was shown; the dedupe only applies when the caller sends `expected_ads_today`, which it controls (`20261209000100_ad_reward_fallback.sql:37`). Only `zad_ad_reward_grant`'s own limits remain.
3. **Security:** `zad-core-intelligence` metered gate lets calls without a user through for non-charged actions (`index.ts`, `Deno.serve` wrapper: `meter.kind ? 401 : handle(req)`; `meter.ts`). With only the anon key, `family_assistant`, `estimate_price`, `web_search`, `gold_price`, `detect_subscriptions`, `nearby_pois`, `bill_classification`, `expense_prediction`, `agent_summary`, `analyze_bank_notification`, `item_images`, `unsplash_image`, `pexels_image`, `fetch_price_shock_warnings`, `fetch_live_market_prices` have no caller check and no per-user limit. Runtime NEEDS-VERIFICATION.
4. **DISCONNECTED:** failed background brain runs are queued to `zad_brain_queue` with trigger daily/event (`zad-brain/index.ts:5570`) but the only consumer reads `trigger='telegram_retry'` (`zad-telegram-bot/index.ts:1540`).
5. **Scale limit:** nightly dream processes `zad_users ... limit(50)` with no order or cursor (`zad-brain/index.ts:4884`); daily brain `limit(500)` (`index.ts:4818`).
6. **Schema drift:** live functions `zad_candidate_cycle_start`, `zad_cycle_window`, `zad_detect_obligations`, `zad_monthly_spend` do not appear in `supabase/migrations` (the last is called by `propose_next_month_budget`).
7. **Stale handoff:** `docs/agent/HANDOFF.md` describes an older branch; `HANDOFF_E25.md` says the "order arrived" button was not built, and no `purchase.received` caller exists in `zad_flutter/lib` (server only: INCOMPLETE).
8. Owner-decision flags left off: `ZAD_HYBRID_MEMORY`, `ZAD_LAYERED_SOLVE`, `ZAD_TWIN_FORECAST` (measurement thresholds not met, per SESSION/HANDOFF notes), `ZAD_SEASONAL_BILLS`, `ZAD_RECURRING_BILLS`, `ZAD_MEMBER_GOALS`, `ZAD_FACT_INFERENCE`, `ZAD_ONDEMAND_PROMPT`.

## 7. DISCONNECTED candidates

### 7.1 Database functions with no caller in Dart, TS, cron, trigger, policy or migration SQL

Name grep only; dynamic SQL, manual operator use and old installed app versions could still call them. SQL-internal and cron callers were excluded as legitimate.

- Whole job queue: `zad_enqueue_job`, `zad_dequeue_jobs`, `zad_ack_job`, `zad_set_kill_switch` (`20261123150000_job_queue.sql`).
- Old proactive helpers: `_agent_car_reminder_for_user`, `_agent_habit_budget_for_user`, `_agent_uncategorized_spend_for_user`, `_agent_user_snoozed`, `agent_brain_health_check`.
- Analytics/legacy: `zad_behavior_patterns`, `zad_brain_stats`, `zad_habit_chips`, `zad_chat_credit_consume`, `zad_skill_touch`, `zad_pet_retention`, `zad_product_retention`, `zad_restock_obs_prune` (a prune nobody schedules).
- Not in repo at all: `zad_candidate_cycle_start`, `zad_cycle_window`, `zad_detect_obligations`.

### 7.2 Tables / views with no code or SQL-body reference

`shopping_recommendations`, `zad_locale_config`, `zad_pantry_calibration`, `zad_pharmacy_signal_rate`, `zad_twin_verdict_counts`, `zad_household_traits_weighted` (anon/authenticated grants, `security_invoker=true`). `zad_my_traits` / `zad_my_muted_traits` are kept for old app builds.

### 7.3 Edge actions with no caller in current code

`agent_summary`, `seasonal_forecast`, `family_analysis`, `bill_classification`, `auto_suggest`, `detect_subscriptions`, `expense_prediction`, `fetch_price_shock_warnings`, `analyze_bank_notification`, `spending_insights`, `pexels_image` (all `zad-core-intelligence`; old app builds may still call them).

### 7.4 Code modules never imported

`_shared/or/recurringBillsMeasure.ts`, `zad-brain/retry.ts`, `zad-brain/scanFixture.ts` (the last two may be test-only).

## 8. Not verified

Runtime behaviour of any feature; secret and flag values in production; cron success and full command text; FCM, Play, AdMob, Telegram webhook configuration; device behaviour of native services; RLS policy correctness table by table (not a security review).
