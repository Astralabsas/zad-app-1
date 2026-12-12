# ZAD integration architecture (read-only audit, 2026-12-12)

Basis: working tree (uncommitted changes present) + snapshot of live DB metadata (260 relations, 132 triggers, 68 cron jobs, 20 realtime tables). Nothing was executed. `lib/` = `zad_flutter/lib/`, `fn/` = `supabase/functions/`, `mig/` = `supabase/migrations/`. Workflow detail is in `ZAD_WORKFLOW_MAP.md`.

## 1. System overview

```mermaid
flowchart TB
  USER((User))
  subgraph FE["Frontends"]
    APP["Flutter app (Riverpod, Hive cache, Outbox)"]
    TG["Telegram bot chat"]
    WID["Android widget ZadBalanceWidget"]
    LIS["zad_bank_listener (notifications, screen events)"]
    GEO["zad_geofence (fences, Wi-Fi presence)"]
  end
  subgraph API["API layer"]
    REST["PostgREST tables (RLS)"]
    RPC["SQL RPCs"]
    EDGE["Edge functions"]
  end
  subgraph AI["AI layer"]
    ROUTER["model router: callModel.ts, keyLanes, visionLanes"]
    BRAIN["zad-brain: chat agent, ingest, proactive, moments"]
    CORE["zad-core-intelligence: vision, recipes, deals, radar"]
    TOOLS["tools: toolDefs, chatTools, validators, exec*.ts"]
  end
  subgraph DATA["Postgres"]
    DOOR["zad_commit_intent + zad_intent_*"]
    TAB[(domain tables)]
    EV[(zad_events ledger)]
    MOM[(zad_voice_moments, agent_tasks)]
    TRIG["triggers"]
    CRON["pg_cron + pg_net"]
    RT["realtime publication"]
  end
  OUT["FCM / Telegram / in-app list"]

  USER --> APP
  USER --> TG
  LIS --> APP
  GEO --> APP
  APP --> WID
  APP --> REST
  APP --> RPC
  APP --> EDGE
  TG --> EDGE
  EDGE --> BRAIN
  EDGE --> CORE
  BRAIN --> ROUTER
  CORE --> ROUTER
  BRAIN --> TOOLS
  TOOLS --> DOOR
  RPC --> DOOR
  RPC --> TAB
  REST --> TAB
  DOOR --> TAB
  DOOR --> EV
  TAB --> TRIG
  TRIG --> MOM
  TRIG -->|"pg_net"| EDGE
  CRON --> MOM
  CRON -->|"pg_net"| EDGE
  MOM --> BRAIN
  BRAIN --> OUT
  TRIG --> OUT
  TAB --> RT --> APP
  EV --> BRAIN
```

## 2. AI router, agents, tools

```mermaid
flowchart LR
  IN["chat / voice / notification / image / cron"] --> BR{"entry"}
  BR -->|"agent_turn"| LOOP["brain tool loop"]
  BR -->|"notification_ingest"| NI["rules + routine model gate"]
  BR -->|"vision actions"| VIS["Groq primary, paid Gemini optional, free pool last"]
  LOOP --> ROUTE["Gemini keys then Groq text model"]
  LOOP --> VAL["validators + minor guard"]
  VAL -->|"write"| DOOR["commitIntent"]
  VAL -->|"money, risky"| CARD["confirm card"]
  CARD --> DOOR
  VAL -->|"read / share"| RPC["snapshot and RPC reads"]
  NI --> PROP["proposals (human confirms)"]
  VIS --> REVIEW["review sheet (human confirms)"]
```

Files: `fn/zad-brain/{index.ts,callModel.ts,keyLanes.ts,toolDefs.ts,chatTools.ts,validators.ts,commitIntent.ts,immediateWrite.ts}`, `fn/zad-core-intelligence/visionLanes.ts`.

Writes of model output **without** a human confirmation: immediate chat writes on explicit requests (deterministic gate, undo offered), nightly memory consolidation into `zad_memory`, insights and reminders derived from notifications (`fn/zad-brain/notificationIngest.ts:212,436,474`), deal and price caches (`zad_web_prices`, `zad_medicine_prices`, `zad_deals`).

## 3. Events, triggers, propagation

```mermaid
flowchart LR
  W["write"] --> P{"through door?"}
  P -->|"yes"| EV[(zad_events)] --> C["behaviour profile, snapshot, traits, goals"]
  P -->|"no"| X["no ledger event"]
  W --> T["table triggers"]
  T --> T1["home_state, trash, achievements, companion XP"]
  T --> T2["Telegram notify (transaction, low stock, insight, app_notification)"]
  T --> T3["voice moments (dose fanout, glucose, SOS, salary)"]
  W --> R["realtime (if published)"]
```

`zad_events` is a ledger, not a bus: no trigger on it dispatches to features (only `zad_events_append_only`, `zad_events_stamp_context`).

### Missing propagation
| Change | What does not happen | Evidence |
|---|---|---|
| App shopping / pharmacy / dose writes | no `zad_events` | section 4 |
| Bank proposal confirmed, direct `zad_record_purchase` | no `zad_events` | `mig/20260913213000_...:273`, `mig/20261104170000_...` |
| Chore assigned | assignee not notified | `mig/20261202010000_family_responsibility.sql:182` |
| Member leaves family | their `zad_inventory.family_id` is not reset | triggers on `family_members`; no such statement in `mig/` |
| Appointments, documents, category budgets written by the bot | not in realtime publication | publication list |
| `zad_debts`, `zad_maintenance_items`, `chat_messages` published | `zad_debts`/`zad_maintenance_items` not in `kLiveTables`; chat polls instead | `lib/shared/sync/live_sync.dart:38` |
| Missed dose | no `zad_pharmacy_doses` row | `ZAD_WORKFLOW_MAP.md` section 6 |

## 4. Direct table writes from the app (bypass the door)

Found with a grep for `.insert(/.update(/.upsert(/.delete(` in `lib/`, resolving the `from()` table.

### 4a. Tables whose domain HAS a door (real bypasses)
| Table | Operation | File:line |
|---|---|---|
| zad_inventory | upsert (non-quantity fields, and legacy whole row) | `lib/shared/inventory/data/inventory_remote.dart:74` |
| zad_inventory | delete | `inventory_remote.dart:87` |
| zad_shopping_list | upsert (every change) | `inventory_remote.dart:136` |
| zad_shopping_list | delete | `inventory_remote.dart:145` |
| zad_pharmacy_items | upsert / update quantity / delete | `lib/shared/pharmacy/data/pharmacy_remote.dart:207,282,292` |
| zad_dose_snoozes | upsert | `pharmacy_remote.dart:302` |
| zad_users | update name / avatar / location | `lib/shared/profile/application/profile_controller.dart:142,187`; `lib/shared/places/data/place_server.dart:76` |

The server side has a guard test for this (`fn/zad-brain` `oneDoor_test.ts`); the app has no equivalent for these tables. Effects: no ledger event, no door validation, no idempotency key, whole-row last-write-wins between family members.

### 4b. Other direct writes (no door domain, or deliberate)
| Table | File:line |
|---|---|
| affiliate_clicks | `lib/features/home/presentation/home_amazon_row.dart:402`; `lib/shared/affiliate/data/affiliate_repository.dart:47,103` |
| affiliate_catalog_requests | `lib/shared/affiliate/application/affiliate_match_controller.dart:108` |
| telegram_bindings (deliberate) | `lib/features/telegram/data/telegram_link.dart:50` |
| zad_private_rows (deliberate, encrypted) | `lib/features/private_space/data/private_rows_remote.dart:59,69,74` |
| zad_place_reminders / zad_place_visits | `lib/features/places/presentation/my_places_screen.dart:193,214,604`; `lib/shared/brain/data/memory_remote.dart:184` |
| zad_fcm_tokens | `lib/features/alerts/data/push_registrar.dart:54` |
| zad_trusted_technicians | `lib/features/maintenance/presentation/trusted_technicians_sheet.dart:108,262` |
| zad_memory / zad_customer_profile | `lib/shared/brain/data/memory_remote.dart:110,150` |
| zad_insights | `lib/shared/insights/data/insights_repository.dart:74` |
| zad_broke_mode / zad_savings_challenges | `lib/shared/modes/data/modes_repository.dart:56,61,77,82` |
| app_notifications | `lib/shared/notifications/application/smart_notifications.dart:176`; `data/notifications_remote.dart:55,73` |
| zad_product_events | `lib/shared/session/product_events.dart:67` |
| family_members | `lib/shared/family/data/family_remote.dart:112,117`; `family_life_remote.dart:439`; `profile_controller.dart:151` |
| chat_messages | `lib/shared/family/data/family_life_remote.dart:47,109,115,124` |
| family_tasbiha / challenges | `lib/shared/tasbiha/data/tasbiha_remote.dart:48,83,120` |

(`family_suhoor` at `lib/shared/prayer/data/suhoor_repository.dart:72` is a local device-store delete, not a table write.)

## 5. Shared services
- Write door and refusal vocabulary: `lib/core/data/commit_my_intent.dart`, `fn/zad-brain/commitIntent.ts`.
- Outbox and live sync: `lib/core/data/sync/`, `lib/shared/sync/live_sync.dart`.
- Commission links: `fn/_shared/commissionLinks.ts`, `lib/shared/affiliate/domain/affiliate.dart`.
- Charging/quota: `zad_charge_once`, `zad_entitlement_consume`, `zad_turn_gate`.
- Product identity duplicated by design in TS and Dart: `fn/_shared/productKind.ts`, `lib/shared/inventory/domain/product_identity.dart`.
- Math engine: `fn/_shared/or/`.

## 6. Duplicate processing and races
| Item | Detail |
|---|---|
| Tick restock on two devices | stock added twice (workflow 4) |
| `agent_confirm` retry | random idempotency key (workflow 13) |
| Shopping lines | uniqueness per user, not per family |
| Shortage producers | Dart, `ranOut.ts`, DB trigger, dose RPC, restock cron |
| Dose reminders | local alarm and server moment (NEEDS-VERIFICATION) |
| Smart notifications | no `dedupe_key` |
| Row upserts on shared rows | last write wins |
| Duplicate tables / shapes | `zad_dose_log` vs `zad_pharmacy_doses`; `shared_grocery_list` (retired, `fn/_schema/orphans_test.ts:18`) vs `zad_shopping_list`; `sent_budget_alerts` vs `sent_telegram_budget_alerts`; `zad_user_budget` mirrors `zad_users`; subscriptions mirrored into obligations; `zad_household_members` mirrors `family_members` per account; memory spread over `zad_memory`, `zad_member_facts`, `zad_customer_profile`, `user_behavior_profile` |

## 7. Circular dependencies
- Function-to-function HTTP loop: bot -> brain (`agent_execute`) and brain -> bot (`realtime_push`, `fn/zad-brain/index.ts:~4344-4365`); parent-digest -> bot; brain -> core-intelligence.
- DB -> edge -> DB loops through pg_net triggers (`notify_telegram_on_*`). No infinite loop was identified; not proven absent.
- Flutter feature-to-feature imports are guarded by `feature_boundaries_test` (not run).

## 8. Isolated, unconsumed, flagged off
- Per-account islands (no household sharing, little or no realtime): documents, maintenance, appointments, debts, private space.
- No reference found in app, functions or DB functions: `shopping_recommendations`, `zad_locale_config`, `zad_household_traits_weighted`, `zad_twin_verdict_counts`, `zad_my_traits`, `zad_my_muted_traits` (the last two kept for old app builds per `AGENTS_CONTEXT.md`).
- FLAGGED-OFF: `ZAD_HYBRID_MEMORY`, `ZAD_LAYERED_SOLVE`, `ZAD_NATIVE_ALARM` (`fn/zad-brain/nativeAlarm.ts:9`), `ZAD_TRENDING_SCRAPE`; `PHARMACY_CHAINS` is empty (`fn/zad-core-intelligence/pharmacyRadar.ts:156`). Flag values in production were not read.

## 9. Security boundary notes
- Several functions set `verify_jwt = false` in `supabase/config.toml` and authenticate themselves (cron secrets, `getUser`, device key). A grep showed a guard in each listed function; the guards were not reviewed line by line.
- `app_notifications` insert policy lets any family member (minors included) write a notification with arbitrary title and text to any other member; the trigger then forwards non-service inserts to Telegram as the bot (`mig/20261123160000_bot_speaks_with_notifications.sql:29`).
- Cron commands embed the project function URL; secrets are read by name, none copied here.

## 10. External services (env var names only; configured as Supabase function secrets unless noted)
| Service | Use | Env names |
|---|---|---|
| Supabase (Postgres, Auth, Storage, Realtime, Edge) | core | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`; app build config `lib/core/env/` |
| Google Gemini | text, vision, TTS, embeddings | `ZAD_API_KEY*`, `ZAD_PAID_KEYS`, `GEMINI_API_KEY`, `ZAD_MODEL_*`, `ZAD_EMBED_MODEL`, `GEMINI_TTS_MODEL` |
| Groq | text, vision, voice | `GROQ_API_KEY`, `GROQ_API_KEY_2`, `ZAD_GROQ_*` |
| Anthropic / Cloudflare AI Gateway | referenced in router code | `ZAD_PROVIDER`, `ZAD_BASE_URL` (active use NEEDS-VERIFICATION) |
| ElevenLabs | voice | `ELEVENLABS_API_KEY` |
| Tavily, Brave, Google CSE/Search | web search | `TAVILY_API_KEY*`, `BRAVE_SEARCH_API_KEY`, `GOOGLE_CSE_*`, `GOOGLE_SEARCH_*` |
| Google Places, LocationIQ, OSM Overpass, Open-Meteo | places, geocoding, weather | `LOCATIONIQ_API_KEY`, Google key names above |
| Telegram Bot API | second frontend, admin, support | `TELEGRAM_BOT_TOKEN`, `TELEGRAM_WEBHOOK_SECRET`, `ZAD_ADMIN_CHAT_ID`, `TELEGRAM_COMMUNITY_CHAT_ID` |
| Firebase Cloud Messaging | push | `FIREBASE_SERVICE_ACCOUNT`; app Firebase config |
| Google Play Developer API / RTDN | billing | `GOOGLE_SERVICE_ACCOUNT_JSON`, `GOOGLE_PLAY_PACKAGE_NAME`, `ZAD_RTDN_SECRET` |
| AdMob SSV | rewarded ads | `ZAD_ADMOB_REWARDED_UNITS` |
| Amazon (Creators API, associate tags) | affiliate | `AMAZON_*` |
| SHEIN | affiliate | `SHEIN_AFFILIATE_ID`, table `zad_shein_affiliate_config` |
| Admitad, DCM Network | offers, coupons | `ADMITAD_*`, `DCM_*` |
| Apify | scraping | `APIFY_API_TOKEN*` |
| Instagram Graph, YouTube, TikTok pages | deals/recipes sources | `INSTAGRAM_*`, `YOUTUBE_API_KEY` |
| Pexels, Unsplash, Wikipedia, USDA | images, food data | `PEXELS_API_KEY`, `UNSPLASH_ACCESS_KEY`, `USDA_API_KEY` |
| Resend | support email | `RESEND_API_KEY`, `SUPPORT_FROM`, `SUPPORT_INBOX` |
| exchangerate-api, open.er-api | FX | `EXCHANGE_RATE_API_KEY` |
| Sentry | app crash reporting | `sentry_flutter` in `zad_flutter/pubspec.yaml` |
| Cron guards | internal | `ZAD_*_CRON_SECRET`, `ADMITAD_SYNC_CRON_SECRET`, `DCM_SYNC_CRON_SECRET`, `ZAD_REALTIME_PUSH_SECRET`, `ZAD_CONFIRM_TRANSACTION_SECRET` |

Storage buckets: `avatars`, `zad-flyers`, `public-docs` (public), `family-chat` (private). Extensions include pg_cron, pg_net, pgmq, vector, pg_trgm.
