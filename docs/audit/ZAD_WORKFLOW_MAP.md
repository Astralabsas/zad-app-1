# ZAD workflow map (read-only audit, 2026-12-12)

## How to read this

- Sources: the **working tree** (branch `fix/product-images-personalized`, which has uncommitted changes) plus a pre-extracted snapshot of live DB metadata (tables, policies, triggers, cron). Nothing was run. Code reading does not prove runtime behaviour.
- Status words: **WORKING** (wired in code), **INCOMPLETE**, **DISCONNECTED**, **FLAGGED-OFF**, **BROKEN**, **NEEDS-VERIFICATION**.
- Short paths: `lib/` = `zad_flutter/lib/`, `fn/` = `supabase/functions/`, `mig/` = `supabase/migrations/`.
- "The door" = `zad_commit_intent` (service_role; `mig/20261202140000_purchase_received_door.sql:57`, later patched by text rewrite) and its app wrapper `zad_commit_my_intent` (`mig/20261231100000_member_profile_door.sql:360`). Only the door appends to the `zad_events` ledger.

## Cross-cutting: the offline outbox

Writes are queued and sent by `lib/app/wiring/outbox_senders.dart:21`. After 8 transient failures or a permanent refusal an entry becomes a dead letter (`lib/core/data/sync/outbox.dart:65,167-197`). The only UI that reads `deadLetters()` is `lib/features/appointments/presentation/appointments_screen.dart:870`. **BROKEN (user feedback):** a refused or exhausted inventory, shopping, pharmacy, dose, money or bank-notification write is shown nowhere, although the repositories' comments say the customer can be shown it (`lib/shared/inventory/data/inventory_repository.dart:295-301`).

## 1. Bank notification -> transaction -> category — WORKING

```mermaid
sequenceDiagram
  participant N as "ZadNotificationListenerService (Kotlin)"
  participant D as "NotificationDrain / Outbox"
  participant B as "zad-brain notification_ingest"
  participant DB as Postgres
  participant U as "User (app or Telegram)"
  N->>N: capture store + seen filter
  N->>D: peek / headless engine (BackgroundDelivery)
  D->>D: classifyBankNotification gate
  D->>B: outbox notificationIngest (JWT or device key)
  B->>DB: insert zad_notification_ingest_events (dedupe_hash)
  B->>B: rules + model gate, fuzzy sibling check
  B->>DB: zad_transaction_proposals (needs_classification / awaiting_confirmation)
  B-->>U: FCM push / Telegram prompt
  U->>DB: zad_resolve_transaction_proposal
  DB->>DB: insert zad_transactions (+ category, trash, moment, telegram triggers)
```

Evidence: `zad_flutter/packages/zad_bank_listener/android/src/main/kotlin/com/aistudio/zad/banklistener/` (`ZadNotificationListenerService.kt`, `CapturedNotificationStore.kt`, `SeenNotifications.kt`, `BackgroundDelivery.kt`); `lib/shared/bank/data/notification_drain.dart:79-112`; `notification_ingest.dart:73`; `lib/features/bank/data/bank_remote.dart:32`; `fn/zad-brain/notificationIngest.ts:286-690`; insert on confirmation `mig/20260820004901_transaction_proposals.sql:143-175` (later redefinitions in `mig/20260913213000_...`); category normalised by trigger `zad_transactions_canonical_category` (`mig/20261005233809_audit_gaps.sql:171`).

Findings:
- AI output is **verified**: nothing is posted without the user's confirmation.
- **NEEDS-VERIFICATION (possible lost transaction):** the dedupe key is `sha256(user, package, title + text)` with no time component (`notificationIngest.ts:303`); once an event is `logged/ignored/rejected` an identical text is answered "duplicate" forever (`:330-332`). Banks whose text carries no date or running balance would lose the second identical purchase. No retention job for this table was found.
- **Events gap:** the confirmation inserts `zad_transactions` directly, not through the door, so no `zad_events` row. Consumers of that ledger (`fn/update-behavior-profile/index.ts:42`, `fn/zad-brain/index.ts:982`) do not see bank spending from it.
- Two members of one family receiving the same shared-card message each get their own row (dedupe is per user).

## 2. Receipt photo -> inventory + expense — WORKING

```mermaid
flowchart TD
  P["camera / gallery"] --> A["zad-core-intelligence analyze_receipt (vision model)"]
  A --> R["review sheet: user picks lines and totals"]
  R --> T["zad_receipt_bank_candidates (bank twin?)"]
  T --> O["outbox recordPurchase"]
  O --> F["zad_record_purchase -> private.zad_record_purchase_impl"]
  F --> X[(zad_transactions)]
  F --> I[(zad_inventory + observations)]
  F --> S["zad_shopping_list ticked"]
  F --> PU[(zad_purchases)]
```

Evidence: `lib/shared/scan/data/receipt_scanner.dart:110`; `fn/zad-core-intelligence/index.ts:3169`; `lib/features/scan/application/camera_actions.dart:104-250`; `lib/shared/scan/data/receipt_bank_door.dart`; `lib/shared/purchases/data/purchases_repository.dart:80-180`; `mig/20261104170000_purchase_stock_by_product.sql:9` plus later `pg_get_functiondef` patches (`20261208000200`, `20261223000000`, `20261231400000`).

- Idempotent: client purchase id, `id_in_use`, duplicate-suspected handling.
- Queued offline: an unanswered "same payment?" is auto-merged with the twin (`purchases_repository.dart:108-120`), without asking.
- **Events gap:** `zad_record_purchase` called directly writes no `zad_events` row (no reference in the function); only the `purchase.received` door path does.
- The function is maintained by rewriting its live definition with text replacement; the repo has no single authoritative body. **NEEDS-VERIFICATION** against live `prosrc`.

## 3. Inventory shortage -> shopping list — WORKING, several producers

```mermaid
flowchart LR
  A["App: addShortages (Dart)"] --> L[(zad_shopping_list)]
  B["Chat/bot: ranOut.ts via door"] --> L
  C["Trigger _zad_restock_link_on_run_out"] --> L
  D["Dose RPC: medicine under one day"] --> L
  E["Cron zad-restock-alerts"] --> N["app_notifications"]
```

Evidence: `lib/shared/inventory/application/pantry_controller.dart:322`, `shopping_list_repository.dart:286`; `fn/zad-brain/ranOut.ts`; trigger `trigger_restock_link_on_run_out`; `mig/20261001120000_restock_only_recurring.sql` (insert with `on conflict`); `fn/zad-restock-alerts/index.ts:48`.

- Shortage rules live in Dart too, contrary to the project rule in `AGENTS_CONTEXT.md` ("no business logic in Dart").
- App writes the list by direct upsert (`lib/shared/inventory/data/inventory_remote.dart:136`), not the door: no ledger event, last write wins on the whole row.
- The open-item unique index is `(user_id, lower(trim(item_name)))`, not per family: two members can each hold an open "milk" line.

## 4. Shopping tick -> restock — WORKING, race across devices

```mermaid
sequenceDiagram
  participant A as "Member A (offline)"
  participant B as "Member B (offline)"
  participant DB as Postgres
  A->>A: buy(line) marks purchased + stocked_at, restock(+q)
  B->>B: buy(same line) marks purchased, restock(+q)
  A->>DB: upsert line, inventory.added (random event id)
  B->>DB: upsert line, inventory.added (different id)
  Note over DB: stock increased twice
```

Evidence: `lib/shared/inventory/application/shopping_controller.dart:126-175`; `inventory_repository.dart` `adjustQuantity` / `_queueIntent`; `stocked_at` is honoured only by the purchase door (`mig/20261208000200_tick_stock_once.sql:35-42`). **NEEDS-VERIFICATION** at runtime; no server guard was found on `inventory.added`.

## 5. Chef -> ingredients -> check and consumption — WORKING

```mermaid
flowchart LR
  I["pantry as text"] --> M["meal_suggestions / recipe_details (model)"]
  M --> S["recipe screen: missing chips -> shopping list"]
  M --> C["CookedSheet: user ticks and adjusts amounts"]
  C --> Q["per item: inventory.consumed intent"]
  Q --> DB[(zad_inventory + zad_events)]
```

Evidence: `lib/features/recipes/data/recipes_remote.dart:52`; `presentation/recipe_detail_screen.dart:203`; `presentation/cooked_sheet.dart:74-85`; ratings `fn/zad-core-intelligence/index.ts:2831`.

- Human confirms AI amounts. Each ingredient is a separate intent: not atomic; a partial failure is silent (see outbox).

## 6. Medication -> reminder -> taken/missed -> escalation

```mermaid
flowchart TD
  U["add medicine"] -->|"direct upsert"| M[(zad_pharmacy_items)]
  M --> LA["local daily alarms (syncDoses)"]
  M --> CR["cron reminders-minutely: zad_enqueue_missed_doses"]
  CR --> VM[(zad_voice_moments dose_due / dose_missed)]
  VM --> SEND["zad-brain sends push / Telegram"]
  VM -->|"trigger fanout"| FAM["followers with granted medicines share"]
  LA --> T["taken"]
  SEND --> T
  T --> RPC["zad_log_pharmacy_dose_atomic"]
  RPC --> D[(zad_pharmacy_doses)]
```

Evidence: `lib/shared/pharmacy/data/pharmacy_remote.dart:207,282,292`; `lib/shared/alerts/application/local_reminders.dart:320-365`; `mig/20261204000000_relative_care.sql:172`; `mig/20261202210000_urgent_unconfirmed_backup.sql:323`; `fn/_shared/doseDoor.ts:142`; `mig/20261001120000_restock_only_recurring.sql`.

- Taken: **WORKING**, idempotent on `(user, item, slot)`.
- **BROKEN: "missed" is never recorded.** No code path inserts `status='missed'` into `zad_pharmacy_doses` (`mig/20261128140000_missed_dose_to_guardian.sql:4` says so), yet "missed in the last 7 days" reads exactly that (`mig/20261128190000_visibility_matrix.sql:337`, `mig/20261129120000_pantry_pharmacy_views.sql:166`). Unless the app or a manual write adds such rows, those lists are always empty. Other views derive "missed" from slot time, so two definitions disagree.
- Two dose tables: legacy `zad_dose_log` is still read (`pharmacy_remote.dart:156`, `fn/zad-brain/voiceMoments.ts:1303`) but no writer was found.
- App doses and medicine edits bypass the door, so no `zad_events` rows.
- Local alarm and server moment can both remind for one dose: **NEEDS-VERIFICATION**.
- Pharmacy delete is a hard row delete (cascade to doses, `zad_pharmacy_doses` FK); a trash trigger captures the item.

## 7. Medicine / prescription scan — WORKING

```mermaid
flowchart LR
  S["photo"] --> C{"server consent, not a minor"}
  C --> V["identify_medicine_image / analyze_prescription_image"]
  V --> R["user reviews and selects"]
  R --> P["pharmacy.add -> outbox -> direct upsert"]
```

Evidence: `lib/shared/pharmacy/data/medicine_scan_remote.dart:172,189`; `fn/zad-core-intelligence/index.ts:3063-3079`; `lib/features/scan/application/document_scan_controller.dart:221`. AI output is reviewed by the user; the final write is not server-validated by the pharmacy domain function (direct table write).

## 8. Glucose -> alerts — WORKING (NEEDS-VERIFICATION end to end)

```mermaid
flowchart LR
  I["manual / meter photo"] --> Q["outbox healthIntent -> health.*"]
  Q --> R[(zad_glucose_readings)]
  R -->|"trigger, fixed thresholds"| A[(zad_glucose_alerts + zad_voice_moments)]
  A --> C["cron glucose-alerts-minutely: unacked -> caregivers"]
  A -->|"trigger zad_urgent_home_route"| H["awake adult at home"]
```

Evidence: `lib/shared/glucose/data/glucose_repository.dart:176`; `meter_scanner.dart:40`; `mig/20261215000200_glucose_alerts.sql`; `mig/20261226000000_home_presence.sql` (`zad_urgent_home_route`).

## 9. Family chore -> assignment -> completion -> notification — INCOMPLETE

```mermaid
sequenceDiagram
  participant P as Parent
  participant DB as Postgres
  participant C as Assignee
  P->>DB: zad_family_chore_assign (pending)
  Note over C: realtime refresh only if the app is open
  C->>DB: zad_family_chore_respond
  C->>DB: zad_complete_chore (locks row, pays reward)
  DB->>DB: insert app_notifications
```

Evidence: `mig/20261202010000_family_responsibility.sql:182,238`; `mig/20260921150000_family_money_through_the_server.sql`; `lib/shared/sync/live_sync.dart`.

- **INCOMPLETE:** assignment writes `family_chores` and `agent_actions` only. No notification, push or voice moment for the assignee was found in the function, triggers or cron.
- `app_notifications` rows have only a Telegram trigger (`notify_telegram_on_app_notification`); no generic FCM fan-out from that table was found.
- Completion is idempotent (`for update` + completed check).

## 10. Invite -> join family — WORKING with serious design flaws

```mermaid
sequenceDiagram
  participant A as "Admin / adult"
  participant J as Joiner
  participant DB as Postgres
  A->>DB: zad_family_invite_prepare(kind, birth_year)
  A-->>J: family code (same code for everyone)
  J->>DB: zad_join_family(code)
  DB->>DB: insert family_members role='member' (no approval)
  DB->>DB: trigger claims the OLDEST open pending invite
```

Evidence: `mig/20261203110000_family_alias_from_profile.sql:40`; `mig/20261202030000_family_pending_invites.sql:77-100`.

- Anyone holding the code joins immediately as an adult `member`; the code works until rotated.
- The pre-set kind and birth year are not bound to an invite token: the first person to join takes the oldest open ones.
- A child who joins is **not** a minor until an admin changes the role (see the ecosystem audit).

## 11. Appointments -> reminders — WORKING

```mermaid
flowchart LR
  A["app form"] -->|"appointment.added via outbox"| D["door"] --> T[(zad_appointments)]
  V["chat / Telegram"] --> D
  T --> C["cron: zad_enqueue_appointment_moments"] --> S["push / Telegram"]
```

Evidence: `lib/features/appointments/data/appointments_repository.dart:240-251`; `mig/20261028030000_past_appointments.sql`. No local (offline) alarm for appointments was found in `local_reminders.dart`. `zad_appointments` is not in the realtime publication, so bot-created rows appear on next fetch. Place reminders are direct table writes.

## 12. Subscriptions / obligations / debts -> alerts — INCOMPLETE

```mermaid
flowchart LR
  W["app: door intents"] --> T[("zad_subscriptions / zad_obligations / zad_debts")]
  T -->|"cron job=subscription_alerts"| TG["Telegram bound users only"]
  T --> SN["app smart notification: subscriptions, only while app runs"]
  T --> BR["brain snapshot"]
```

Evidence: `fn/zad-telegram-bot/index.ts:796-900,3784`; `lib/shared/notifications/application/smart_notifications.dart:118-190`.

- No dedicated push due-date alert for obligations to users without Telegram was found, and none at all for `zad_debts`. **NEEDS-VERIFICATION** (the model may raise an insight).
- Smart notifications insert `app_notifications` from the device without a `dedupe_key` (`smart_notifications.dart:176`): two devices can duplicate.
- A trigger mirrors bill-like subscriptions into obligations (`zad_subscriptions_bills_to_obligations`): two representations of one bill.

## 13. Chat command -> tool -> door -> undo

```mermaid
sequenceDiagram
  participant U as User
  participant B as zad-brain
  participant DB as Postgres
  U->>B: agent_turn (request_id)
  B->>B: model picks tool, validators, minor guard
  alt immediate (explicit request)
    B->>DB: zad_commit_intent (key runId + input hash)
    B->>DB: agent_actions (undo_id)
  else confirm card
    B-->>U: proposal
    U->>B: agent_confirm(tool, input)
    B->>DB: zad_commit_intent (key = random UUID)
  end
  U->>DB: zad_agent_undo
```

Evidence: `lib/shared/chat/data/agent_remote.dart:151,250`; `lib/shared/chat/application/chat_controller.dart:465-510`; `fn/zad-brain/index.ts:3395-3422`; `fn/zad-brain/commitIntent.ts` (`intentKey`); `fn/zad-brain/immediateWrite.ts`; `mig/20261202120000_household_privacy_and_learned_log.sql:706`.

- **Idempotency gap:** `agent_confirm` passes no event key and no run id, so the door's key is random. A retry after a lost response (the card stays on error, `chat_controller.dart`) writes again unless that tool has its own duplicate check. `log_transaction` has a 10-minute same-amount check (`fn/zad-brain/execTransactions.ts:25-75`); other confirmable tools are **NEEDS-VERIFICATION**.
- The client returns `input` to the server; the server re-validates through `runTool` but does not compare it with what was proposed.
- Undo refuses when newer actions exist on the row; it restores from `zad_trash`.

## 14. Offers -> recommendation -> affiliate click — WORKING, no closed loop

```mermaid
flowchart LR
  CR["crons: flyers / TikTok / YouTube / DCM / trends"] --> D[("zad_deals, zad_affiliate_offers")]
  D --> BR["find_deals / home_deals"]
  BR --> UI["cards with commission links"]
  UI --> K[("affiliate_clicks insert from app")]
```

Evidence: cron list (`deals-*`, `dcm-sync-weekly`); `lib/shared/affiliate/data/affiliate_repository.dart:47,103`; `fn/_shared/commissionLinks.ts`; freshness gate `fn/_shared/dealFreshness.ts` / `zad_deal_fresh`. Clicks are client-written and unverified; no conversion import was found.

## 15. Subscription purchase -> entitlement — WORKING

```mermaid
sequenceDiagram
  participant A as App
  participant G as Google Play
  participant V as verify-purchase
  participant DB as Postgres
  A->>G: buy
  A->>V: purchaseToken (JWT)
  V->>G: androidpublisher check
  V->>DB: token holder check, zad_set_tier, store token
  G-->>DB: zad-billing-webhook (RTDN) updates known tokens
```

Evidence: `lib/shared/billing/data/play_billing.dart:360-410`; `fn/verify-purchase/index.ts:60-220`; `fn/zad-billing-webhook/index.ts`. Ad rewards: `fn/admob-ssv/redeem.ts` (unique `transaction_id`, released on grant failure). The token is stored after `zad_set_tier` in a separate statement: **NEEDS-VERIFICATION** of the failure window.

## 16. Account deletion — WORKING

```mermaid
flowchart LR
  A["app -> delete-account"] --> R["zad_request_account_deletion (14 days)"]
  R --> X["remove Telegram binding, FCM tokens, cancel agent tasks"]
  R -->|"sign in and restore"| C["zad_cancel_account_deletion"]
  R --> P["cron account-purge-daily -> zad_purge_account_data"]
  P --> S["cron account-storage-purge (files)"]
```

Evidence: `fn/delete-account/index.ts:34`; `mig/20261108140000_account_deletion_grace_and_audit.sql`; `mig/20261203080000_account_purge_complete.sql` (shared inventory passes to an heir); `lib/app/account_restore.dart:40`; `fn/account-storage-purge/index.ts`. Guard test `fn/_schema/account_purge_test.ts`.
