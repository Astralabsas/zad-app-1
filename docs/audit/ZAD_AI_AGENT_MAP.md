# ZAD - AI Agent Map

Audit date: 2026-12-12. Read-only code audit of the working tree (branch `fix/product-images-personalized`, with uncommitted changes). Code reading does not prove model behaviour, key availability or flag values.

Paths below are relative to `supabase/functions/` unless they start with another top folder.

## 1. Frameworks

No LangGraph, LangChain, Mem0, Graphiti, LlamaIndex, CrewAI or AutoGen: a case-insensitive grep over `supabase/functions`, `zad_flutter/lib` and `pubspec.yaml` returned nothing (matches the decision in `AGENTS_CONTEXT.md`). The agent loop, routing, memory and provider layer are hand-written TypeScript on Deno; memory lives in Postgres with `pgvector`.

## 2. Component overview

```mermaid
flowchart LR
  APP["Flutter app"] -->|"agent_turn / agent_turn_stream / agent_confirm"| BRAIN["zad-brain"]
  APP -->|"notification_ingest, store_arrival, place_event"| BRAIN
  APP -->|"vision, voice, chef, text actions"| CORE["zad-core-intelligence"]
  APP -->|"tickets"| SUP["zad-support"]
  TG["Telegram user"] --> BOT["zad-telegram-bot"]
  BOT -->|"agent_turn / agent_confirm / agent_execute (service key)"| BRAIN
  BOT -->|"vision, voice_agent"| CORE
  BOT -->|"direct TTS"| GEM["Gemini API"]
  BRAIN -->|"callCoreIntel: web_search, meal_suggestions, deals, flyers"| CORE
  CRON["pg_cron"] -->|"cron secrets"| BRAIN
  CRON --> BOT
  BRAIN --> LLM["Gemini pool, then Groq"]
  CORE --> LLM
  CORE --> EXT["search, places, TTS, image providers"]
  BRAIN -->|"zad_commit_intent"| DB[("Postgres")]
  BOT -->|"some direct writes and RPCs"| DB
  CORE --> DB
  BRAIN -->|"RPC"| OR["_shared/or solvers (pure functions)"]
```

## 3. Agents

"Agent" here means a model-driven (or rule-driven) actor with its own entry point. Only A1, A2 and A3 run a real tool loop.

| ID | Agent | Entry | Inputs | Outputs | Executes or talks | Memory / data | Failure handling |
|---|---|---|---|---|---|---|---|
| A1 | Chat agent | `agent_turn`, `agent_turn_stream` (`zad-brain/index.ts:2297-3395`) | message, history (`zad_chat_turns`), full account snapshot (`buildSnapshot`, `index.ts:680`), memory, skills, agent mail | reply, executed list, proposals, stream frames | Executes (113 tools) | everything in the snapshot; service role | Gemini chain, then Groq; fast path without model; refund on failure (`gate.ts`); claim guards replace unbacked "done" replies (`specialists.ts`) |
| A2 | Daily analyst | `run_daily_brain` -> trigger `daily` (`index.ts:4803`, `5502-5700`) | snapshot, staff notes, web research | insights, questions, a few writes | Executes (`toolDefs.ts`, 18 tools, **no confirmation filter**) | `zad_brain_runs`, `zad_insights` | queues to `zad_brain_queue`, which nobody drains for this trigger |
| A3 | Scheduled-task agent | `process_agent_tasks` (`agentTasksRunner.ts`), cron every 5 min | `agent_tasks.task_description` | push/in-app text, tool writes | Executes (all chat tools; confirm-required ones refused, `agentTasksRunner.ts:317`) | same snapshot | status `done_with_issue`, pacing and fasting holds |
| A4 | Event/geofence brain | default trigger path (`index.ts:5500`) | user JWT + trigger | as A2 | Executes | as A2 | as A2 |
| A5 | Nightly dream reflection | `nightly_dream_reflection` (`index.ts:4872-5145`) | 50 users, pantry, spend, memories | memory notes, links, shopping lines | Executes | `zad_memory*` | per-user try/catch |
| A6 | Proactive scan | `run_proactive_scan` -> SQL `agent_proactive_scan` | DB state | `agent_tasks` | No model | - | non-200 on failure |
| A7 | Staff round ("departments") | `staff.ts`, inside A2 | household data | notes in `zad_agent_messages` | No model, no writes to user data | agent mail | best effort |
| A8 | Moments / voice moments | `process_voice_moments` (`voiceMoments.ts`, about 30 moment kinds) | `zad_voice_moments` queued by SQL cron | push, Telegram text/voice, in-app | Text only (model composes; sends messages) | snapshot slices | quiet hours, caps, templates |
| A9 | Notification reader | `notification_ingest` (`notificationIngest.ts`, `notificationGate.ts`) | bank/app notification text | proposals, questions | Writes proposals, not money | `zad_bank_formats`, ingest events | rules gate before model |
| A10 | Deal collectors | `deals_*_run`, `social_recipes_run`, `trends_week_run`, `fuel_price_run` | search, social, flyer sources | `zad_deals`, recipes, prices | Writes catalog data | none per user | caps (`cseBudget`, quota tables) |
| A11 | Core intelligence actions | `zad-core-intelligence/index.ts` | per action payload | JSON / audio | Text and vision only (catalog and cache writes) | `ai_response_cache`, partial profile | lane fallbacks, 200 with `ok:false` for health images |
| A12 | Telegram bot | `zad-telegram-bot/index.ts` | text, voice, photo, buttons | replies | Delegates to A1; also its own flows | `zad_chat_turns`, pending tables | retry queue (`telegram_retry`, 3 attempts, 30 min) |
| A13 | Support assistant | app `support_assistant.dart` -> `zad-brain` chat with `open_support_ticket`; `zad-support` for tickets | complaint | ticket, email, live handoff | Writes ticket | `zad_support_*` | silent while a human is live |
| A14 | Evaluators | `eval_run`, `bank_eval_run`, `or_measure`, `twin_forecast_measure`, `acceptance_probe`, `tools_probe` | fixed cases | `zad_eval_results`, `zad_eval_nights`, measurements | test accounts only | `evals/cases.ts`, `judge.ts`, `lessons.ts` | separate key lane (`ZAD_EVAL_KEY`) |

### 3.1 "Specialists" are not separate agents

`specialists.ts` defines finance, pantry, pharmacy, family, home and general. `routeSpecialists(message)` is deterministic keyword routing that adds a prompt block and narrows the tool list for the single A1 call. They have no own memory, loop or model. `agentMail.ts` records what a "specialist" did as a message to "the brain": this is a log table read back into the next prompt, not agent-to-agent dialogue.

### 3.2 One chat turn

```mermaid
sequenceDiagram
  participant C as "App or Bot"
  participant B as "zad-brain"
  participant M as "Model (Gemini, Groq)"
  participant D as "Postgres"
  C->>B: agent_turn
  B->>D: rate/charge gate (zad_charge_once, entitlements)
  alt fast path or fact answer
    B-->>C: reply without model
  else model path
    B->>D: snapshot, memory, skills, agent mail, history
    B->>M: system prompt and narrowed tools
    M-->>B: tool calls
    B->>B: validateTool (limits, child rules), joke/advice guards
    alt confirm-required and not an explicit request
      B-->>C: proposal card
      C->>B: agent_confirm
    end
    B->>D: zad_commit_intent or RPC
    B->>M: tool results
    M-->>B: reply
    B->>B: number, leak, health and unbacked-claim guards
    B-->>C: reply, executed, undo ids
  end
```

### 3.3 Proactive and background paths

```mermaid
flowchart TD
  C1["cron reminders-minutely and enqueue jobs"] --> VM[("zad_voice_moments")]
  C2["cron voice-moments-processor"] --> A8["A8 moments"]
  VM --> A8
  A8 --> OUT["FCM, Telegram, in-app"]
  C3["cron agent-proactive-scan-hourly"] --> A6["A6 SQL scan"] --> AT[("agent_tasks")]
  C4["cron agent-tasks-processor"] --> A3["A3 task agent"]
  AT --> A3 --> OUT
  C5["cron brain-daily-analysis"] --> A2["A2 daily analyst"] --> INS[("zad_insights")]
  A2 -.->|"on model failure"| Q[("zad_brain_queue: never drained")]
  C6["cron nightly-dream-reflection"] --> A5["A5 dream"] --> MEM[("zad_memory")]
  A7["A7 staff round"] --> MAIL[("zad_agent_messages")] --> A1["A1 chat"]
```

## 4. Chat tools (`zad-brain/chatTools.ts`, 113 tools)

Writes go through `zad_commit_intent` ("intent x.y") unless a table or RPC is named. Some listed RPCs only read (for example `zad_budget_state`, `zad_forward_ledger`, `zad_area_trends`). Derived by parsing the `case` blocks in `exec*.ts`; writes made inside helper functions may not show, so "no write found" is not a proof. "none" in the last column means it runs inside the turn without a button.

| Tool | Writes / RPC called | Confirmation |
|---|---|---|
| log_transaction | intent money.logged, intent money.purchase, intent money.updated, rpc zad_bank_twin_service | card, unless explicit request is executed at once with undo |
| allocate_income | intent money.updated | none |
| update_transaction | intent money.updated | card, unless explicit request is executed at once with undo |
| delete_transaction | intent money.deleted | card, unless explicit request is executed at once with undo |
| log_cash_withdrawal | intent money.cash_withdrawn | none |
| log_cash_spend | intent money.cash_withdrawn | none |
| set_monthly_limit | intent money.limit_set | card, unless explicit request is executed at once with undo |
| set_category_budget | intent money.category_budget_set | none |
| add_inventory_item | intent inventory.added, intent inventory.deleted, rpc zad_record_observation | none |
| update_inventory_qty | intent inventory.quantity_set, intent inventory.restock_mode_set, rpc zad_record_observation | none |
| consume_item | intent inventory.consumed, rpc zad_record_observation | none |
| delete_inventory_item | intent inventory.deleted | none |
| add_pharmacy_item | intent pharmacy.added, intent pharmacy.updated | none |
| add_shopping_item | intent shopping.added | none |
| update_pharmacy_item | intent pharmacy.updated | none |
| complete_shopping_item | intent inventory.added, intent shopping.completed | none |
| delete_shopping_item | intent shopping.deleted | none |
| set_transaction_category | intent money.updated, rpc zad_record_correction | none |
| set_market | intent settings.market_set | none |
| log_pharmacy_dose | intent pharmacy.dose_taken | none |
| delete_pharmacy_item | intent pharmacy.deleted | none |
| add_subscription | intent subscription.added | none |
| update_subscription | intent subscription.updated | none |
| delete_subscription | intent subscription.deleted | none |
| add_debt | intent debt.added | none |
| update_debt | intent debt.updated | none |
| delete_debt | intent debt.deleted | none |
| add_obligation | intent obligation.added | none |
| update_obligation | intent obligation.updated | none |
| delete_obligation | intent obligation.deactivated | none |
| add_maintenance_item | intent maintenance.added | none |
| update_maintenance_item | intent maintenance.updated | none |
| delete_maintenance_item | intent maintenance.deleted | none |
| save_document | intent document.saved | none |
| delete_document | intent document.deleted | none |
| update_emergency_fund_balance | intent settings.emergency_fund_set | none |
| add_appointment | intent appointment.added | none |
| update_appointment | intent appointment.updated | none |
| delete_appointment | intent appointment.deleted | none |
| find_appointments | read | none |
| update_customer_profile | intent settings.cycle_start_set, table zad_customer_profile | none |
| start_savings_challenge | intent goal.challenge_started, rpc zad_budget_state | none |
| stop_savings_challenge | intent goal.challenge_stopped | none |
| set_broke_mode | rpc zad_budget_state, table zad_broke_mode | none |
| add_place_reminder | table zad_place_reminders | none |
| cancel_place_reminder | table zad_place_reminders | none |
| schedule_task | table agent_tasks | none |
| set_life_goal | intent goal.cancelled, intent goal.set, rpc zad_goal_ensure_review | none |
| add_goal_progress | intent goal.progress | none |
| weather_forecast | no write found (read/compute) | none |
| store_location | no write found (read/compute) | none |
| home_health_score | no write found (read/compute) | none |
| propose_next_month_budget | rpc zad_monthly_spend | none |
| learn_skill | rpc zad_skill_upsert | none |
| forward_ledger | rpc zad_forward_ledger | none |
| start_family_poll | table chat_messages | none |
| relay_to_partner | chat_messages (family relay) | none |
| ask_partner_pantry | no write found (read/compute) | none |
| emergency_card | rpc zad_memory_recall_entities | none |
| plan_gathering | rpc zad_budget_state | none |
| add_gathering_to_list | rpc zad_budget_state | none |
| set_sleep_window | intent settings.sleep_cleared, intent settings.sleep_set | none |
| mark_subscription_paid | intent subscription.updated | card required |
| add_shortages_to_shopping | rpc zad_occasional_items | none |
| snooze_pharmacy_dose | zad_dose_snoozes (`_shared/doseDoor.ts`) | none |
| report_price | rpc zad_crowd_allowed, rpc zad_report_price_for | none |
| clear_place_visits | table zad_place_visits | none |
| rate_recipe | table ai_response_cache, table zad_recipe_feedback | none |
| dismiss_insight | rpc zad_memory_upsert_sourced, table zad_insights | none |
| set_app_setting | intent settings.app_flag_set | none |
| delete_memory | table zad_memory | none |
| restore_deleted | rpc zad_trash_restore | none |
| share_memory_with_family | rpc zad_memory_share_with_family | none |
| handover_card | rpc zad_budget_state | none |
| decision_impact | rpc zad_budget_state | none |
| confirm_life_shift | table zad_life_circumstances | none |
| set_life_circumstance | table zad_life_circumstances | none |
| end_life_circumstance | table zad_life_circumstances | none |
| household_resilience | no write found (read/compute) | none |
| log_decision | table zad_decision_log | none |
| query_family | no write found (read/compute) | none |
| find_nearby_stores | no write found (read/compute) | none |
| suggest_product | rpc zad_affiliate_matches | none |
| medicine_price | no write found (read/compute) | none |
| check_price_online | no write found (read/compute) | none |
| web_search | no write found (read/compute) | none |
| family_digest | rpc zad_family_digest | none |
| family_mediation | no write found (read/compute) | none |
| weekly_savings_plan | rpc zad_memory_upsert_sourced | none |
| answer_same_product | rpc zad_product_merge_for, rpc zad_product_not_same_for | none |
| save_trusted_technician | table zad_trusted_technicians | none |
| add_household_person | intent household.person_added | card required |
| remember_occasion | rpc zad_memory_set_occasion_sourced | none |
| remember | zad_memory (via zad_memory_* RPCs), zad_memory_pending | none |
| suggest_recipes | read (core recipes) | none |
| app_command | none (UI command only) | none |
| read_house | no write found (read/compute) | none |
| open_support_ticket | table zad_support_tickets | none |
| gold_price | no write found (read/compute) | none |
| fetch_current_exchange_rate | no write found (read/compute) | none |
| area_trends | rpc zad_area_trends | none |
| check_price_trend | no write found (read/compute) | none |
| restock_on_budget | no write found (read/compute) | none |
| plan_menu | no write found (read/compute) | none |
| check_medicine_reorder | no write found (read/compute) | none |
| plan_gathering_time | no write found (read/compute) | none |
| safe_daily_spend | rpc zad_budget_state | none |
| decide_restock | no write found (read/compute) | none |
| check_constraint_conflicts | rpc zad_budget_state | none |
| where_to_buy | no write found (read/compute) | none |
| set_item_preference | rpc zad_set_item_preference | none |
| find_deals | no write found (read/compute) | none |
| get_nearby_deals | no write found (read/compute) | none |

Flag-gated or meta tools defined outside that list: `apply_goal_adjustment` (`memberGoalApply.ts`, FLAGGED-OFF `ZAD_MEMBER_GOALS`; needs a server offer plus explicit consent), `set_native_alarm` (`nativeAlarm.ts`, FLAGGED-OFF `ZAD_NATIVE_ALARM`), `load_tools` (`lazyTools.ts`, only with `ZAD_ONDEMAND_PROMPT`). Engine tools (`restock_on_budget`, `plan_menu`, `plan_gathering_time`, `safe_daily_spend`, `check_medicine_reorder`, `check_constraint_conflicts`, `decide_restock`) wrap `_shared/or` solvers and have their numbers checked by `engineGuard.ts`.

Other tool entry points: `agent_execute` runs a fixed non-money list without a model (`ingressTools.ts:7`), used by Telegram buttons; `agent_confirm` accepts only `CONFIRM_REQUIRED_TOOLS` (`validators.ts:1492`).

### 4.1 Background analyst tools (`toolDefs.ts`, A2/A4)

| Tool | Writes | Confirmation |
|---|---|---|
| emit_insight, ask_user, monthly_review, salary_plan, suggest_challenge, what_i_held_back | `zad_insights` or read-only summaries | none |
| suggest_budget_change | `zad_insights` card only | customer answers card |
| remember, link_memory | `zad_memory*`, `zad_memory_links` | none |
| add_shopping_item, update_inventory_qty, delete_inventory_item, set_transaction_category | intents `shopping.*`, `inventory.*`, `money.updated` | none |
| merge_duplicate_expense | intent `money.deleted` (`execShoppingBudget.ts:177`) | **none; validator is `() => ({ ok: true })`** |
| reconcile_cash_balance | intent `money.logged` | none |
| confirm_cycle_start, confirm_obligation | intents `settings.cycle_start_set`, `obligation.added` | none; must match snapshot detection |
| forward_ledger | read | - |

## 5. Memory and shared context

| Store | Written by | Read by |
|---|---|---|
| `zad_chat_turns` (shared conversation) | app turns via `recordSharedTurn`, bot, proactive messages (`_shared/conversationLog.ts`) | A1, bot, moments |
| `zad_memory`, `_entities`, `_mentions`, `_links`, `_pending`, `_reviews` | `remember`, dream, reflection, app memory screen (`zad_memory_upsert`) | A1, A2, A8, app |
| embeddings (model `ZAD_EMBED_MODEL`, default `gemini-embedding-001`) | `embedAndLinkNote` | `zad_memory_semantic_search`; hybrid text+vector `zad_memory_hybrid_search` FLAGGED-OFF (`ZAD_HYBRID_MEMORY`) |
| `zad_skills` | `learn_skill` | A1 prompt |
| `zad_customer_profile`, `user_behavior_profile`, `zad_household_twin` | chat tool, `update-behavior-profile` | A1, core personal prompts |
| `zad_agent_messages` | A1, A3, A7 | A1/A2 prompt, staff screen |

Memory pruning: `zad-memory-prune-weekly`. Family privacy: other members' balances, goals and tasbiha are excluded from the snapshot (`snapshotFamily.ts`); `query_family` adds only children's balances for an admin.

Shared between agents: snapshot builder, chat prompt builder, `runTool` and validators (A1, A2, A3), memory, chat turns, agent mail. Not shared: `zad-core-intelligence` prompts see neither chat history nor memory, and `zad-support` sees only the submitted ticket.

## 6. Providers, keys, fallbacks

| Area | Configuration (env names only) |
|---|---|
| Brain models | `ZAD_PROVIDER` (code default `anthropic`, so production depends on the secret), `ZAD_MODEL_AGENT` (default `gemini-3.5-flash-lite`), `ZAD_MODEL_FALLBACKS`, `ZAD_GROQ_TEXT_MODEL`, `ZAD_DECISION_GROQ_MODEL`, `ZAD_BASE_URL`, `ZAD_API_KEY`, `ZAD_GEMINI_BUDGET_MS` |
| Core models | `ZAD_MODEL_ROUTINE`, `ZAD_MODEL_BRAIN`, `ZAD_MODEL_TEXT`, `ZAD_TEXT_FALLBACKS`, `ZAD_VISION_FALLBACKS`, `ZAD_GROQ_VISION_MODEL`, `ZAD_GROQ_SEARCH_MODELS` |
| Key pools | `ZAD_API_KEY_n`, `ZAD_PAID_KEY_n` / `ZAD_PAID_KEYS`, `GROQ_API_KEY`, `GROQ_API_KEY_2`, `ZAD_BACKGROUND_KEYS`, `ZAD_EVAL_KEY` (`_shared/keyPool.ts`, `zad-brain/keyLanes.ts`, `_shared/deadKeys.ts`) |
| Lanes | paid, free, free_busy (forced to Groq), background, eval, internal (`keyLanes.ts`) |
| Vision order | Groq primary; paid Gemini first for sensitive kinds if present; free Gemini never for glucose, medicine, prescription, statement (`zad-core-intelligence/visionLanes.ts`) |
| STT | `voice_agent` in core (`whisper.ts`) |
| TTS | Gemini, then Azure fallback (`voice.ts`, `azureVoice.ts`, `_shared/zadVoice.ts`); ElevenLabs env present; bot calls Gemini directly (`zad-telegram-bot/voiceAlert.ts:129`) |

## 7. OR solvers and decision code (`_shared/or`)

Wired: attention budget and speak decision, TSB forecasting and calibration (flag), LP/MILP basket and layered solve (`ZAD_LAYERED_SOLVE` off), chore assignment, menu plan, gathering time, travel companion, safe spend, medicine run-out, pharmacy shortage, restock alerts, trend surge, bandit tone (`ZAD_BANDIT_TONE` off), fact inference (`ZAD_FACT_INFERENCE` off), seasonal bills (`ZAD_SEASONAL_BILLS` off), recurring bills (`ZAD_RECURRING_BILLS` off), visibility matrix, cross-member leak check, joke filter, glucose and health-inference guards, number guard, minor guard, undo policy. Unimported: `recurringBillsMeasure.ts`. These are pure code, not agents.

## 8. Guardrails, limits, charging

- Tool layer: per-tool validators and per-run counts (`validators.ts`), 3-strike abort, `CONFIRM_REQUIRED_TOOLS`, `CHILD_BLOCKED_TOOLS`, joke and advice-question blocks, scam detection (`moneySafety.ts`), single write door with idempotency, undo (`agent_actions`, `zad_agent_undo`).
- Reply layer: unbacked write/delete/limit/reminder claim replacement, snapshot-leak refusal, engine number guard, health and glucose guards, untrusted data in `=== SECTION ===` blocks.
- Charging: `zad_charge_once`, `zad_entitlement_consume`, `zad_free_load_take`, `ZAD_FREE_DAILY_BUDGET`, `ZAD_AGENT_DAILY_REQUEST_CAP`, `ZAD_AGENT_DAILY_TOKEN_CAP`, test cap `ZAD_TEST_DAILY_CAP`, per-minute/day meters in `zad-core-intelligence/meter.ts`. The charge gate fails open if `zad_charge_once` errors (`zad-brain/gate.ts:39`).
- Not charged: `notification_ingest`, `store_arrival`, daily/event/geofence triggers (product decision noted in comments at `index.ts:5466,5499`). The event trigger path is callable with a user JWT and shows no usage cap in that block.

## 9. Duplication, conflicts, disconnected parts

**Duplication**
- App vs Telegram: the core turn is correctly shared (bot calls `zad-brain`). Duplicated around it: TTS (bot's own Gemini call vs `voice.ts`), receipt/pharmacy photo handling and pending-confirmation state (`telegram_pending_*` vs app cards), weekly check-in and deal/feedback buttons, weekday/dialect localisation (`botDialect.ts`), chat charging (bot has no idempotency key, stated in `AGENTS_CONTEXT.md`).
- Two tool catalogs (`toolDefs.ts`, `chatTools.ts`) with overlapping names and different confirmation behaviour.
- Two chat-like text surfaces in core (`family_assistant`, `agent_summary`, `explain` in brain) with their own prompts, outside the chat agent's memory and guards.
- Two memory retrieval paths (semantic vs hybrid flag); two run-out models were unified only recently (migrations `20261231910000`, `...920000`).

**Conflicting responsibilities**
- Proactive messages can originate from A2, A3, A8, the bot's cron jobs and SQL triggers. Coordination exists (`attention.ts`, `shared.ts` pacing, message budget) but is per path; end-to-end de-duplication is NEEDS-VERIFICATION.
- Unattended A2 can delete a transaction (`merge_duplicate_expense`) while the same action class requires a card in chat (`delete_transaction`). The validator accepts anything and the executor checks only that `drop_id` belongs to the user, not that `keep_id` exists or matches. Undo exists (trash, `agent_actions`).

**Child boundary gaps**
- `CHILD_BLOCKED_TOOLS` does not include `log_cash_withdrawal`, `log_cash_spend` or `allocate_income` (all write the ledger) and the cash tools need no confirmation (`validators.ts:448,1492-1525`; `execShoppingBudget.ts:277`). The DB money door showed no child check by grep. Reachable mainly via Telegram or an unlocked app; runtime NEEDS-VERIFICATION. Part is an explicit owner decision for confirmation (comment at `validators.ts:1494`), not for child access.

**Disconnected**
- `zad_brain_queue` rows with trigger daily/event have no drainer.
- Job queue RPCs (`zad_enqueue_job`, `zad_dequeue_jobs`, `zad_ack_job`, `zad_set_kill_switch`) have no caller.
- Unused core actions (see feature inventory 7.3).
- `memberGoalExamples` and some `_shared/or` helpers are only reachable behind flags.

**Real execution vs text only:** A1, A2, A3, A5 write data. A8, A11, A13 mainly produce text/audio. A6 and A7 are deterministic code with no model. Nothing here is a multi-agent system in the sense of models negotiating with each other.

## 10. Not verified

Which provider and model production actually uses (secrets override defaults); flag values; model tool-selection accuracy; whether guards catch real outputs; cron success; key quotas; Telegram webhook state; voice quality.
