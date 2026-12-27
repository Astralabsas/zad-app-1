# Production Feature Flags Rollout Checklist

> Grounded audit of all runtime Edge Function flags (`Deno.env.get`), database kill-switches (`public.zad_kill_switches`), and Flutter compile-time flags (`--dart-define`). All flags below default to **OFF** unless explicitly noted.

**Since 2026-12-20 new switches live in `supabase/functions/_shared/switches.ts`**, because the project is at the 100-secret limit. Change a line there and merge; a secret with the same name still wins. On there: `ZAD_FAMILY_MESH`, `ZAD_FAMILY_THANKS`. Migration `20261233190000` turned on the database flags `family_mesh` and `family_council`.

---

## 1. Flag Inventory & Exact Activation Prerequisites

| Flag | Layer | Where Checked | Default | Prerequisites Before Enabling |
|---|---|---|---|---|
| `ZAD_ATTENTION_CAP` | Edge (`_shared/attentionCap.ts`, `zad-brain/push.ts`, `index.ts`) | `=== "1"` | OFF | SQL RPC `zad_attention_take` + `zad_attention_sends` & `zad_attention_digests` tables (`20261232180000_attention_held.sql`, `20261232180100_attention_digest_cron.sql`). Enable **first** before proactive notification flags. |
| `ZAD_ONDEMAND_PROMPT` | Edge (`zad-brain/index.ts`, `specialists.ts`) | `=== "1"` | OFF | Nightly eval & `promptBudget_test.ts` / `onDemandPrompt_test.ts` green; reduces prompt token load via `load_tools` + intent-gated rules. |
| `ZAD_INTENT_ROUTER` | Edge (`zad-brain/intentRouterWiring.ts`) | `=== "1"` | OFF | Valid Groq pool (`ZAD_GROQ_KEY_*` / `GROQ_API_KEY`); timeout hard-capped at `1200ms` with silent fallback to regex `intentToolHints`. |
| `ZAD_ONE_CARD` | Edge (`zad-brain/oneCard.ts`, `index.ts`) | `"1" \| "true" \| "on"` | OFF | Client support for `bundle` proposal cards (`zad_flutter` proposal renderer); routes each confirmed line through `runTool`. |
| `ZAD_STOCK_ASK` | Edge (`zad-brain/stockAskWiring.ts`, `index.ts`) | `"1" \| "true" \| "on"` | OFF | `family-morning-digest` cron active; `ZAD_ATTENTION_CAP=1` recommended so `pushToDevice` enforces daily attention cap. |
| `ZAD_AWARE` | Edge (`zad-brain/awareWiring.ts`, `familyAwareWiring.ts`, `index.ts`) | `=== "1"` | OFF | `run_wake_suggestions` hourly cron + `zad_attention_sends` + `ZAD_ATTENTION_CAP=1`; verify `zad_active_user_ids` RPC & `awareWiring_test.ts` green. |
| `ZAD_WEATHER_ALERTS` | Edge (`zad-brain/weatherDrift.ts`, `agentTasksRunner.ts`) | `"1" \| "true" \| "on"` | OFF | `agent_tasks` cron active, fresh `zad_users.last_lat`/`last_lon`, `zad_voice_moments` table (`20260914003000`); caps at 25 users/run, 6h dedupe. |
| `ZAD_CARE_PLANS` | Edge (`zad-brain/careContext.ts`, `awareWiring.ts`, `index.ts`) | `=== "1"` | OFF | `zad_health_context` & `zad_care_checks` tables (`20261215000000`); adult accounts only (`!viewerMinor`), guarded by `glucoseGuard`. |
| `ZAD_AFFILIATE_BASKET` | Edge (`zad-brain/affiliateBasket.ts`, `specialists.ts`, `index.ts`) | `=== "1"` | OFF | Owner Amazon Associate tags (`AMAZON_ASSOCIATE_TAG_EG`/`_SA`), active `zad_affiliate_offers` for SHEIN, `affiliateBasket_test.ts` green; blocked for child accounts (`CHILD_BLOCKED_TOOLS`). |
| `ZAD_MCP` | Edge (`zad-mcp/mcp.ts`) | `=== "1"` | OFF | **Blocked until** OAuth tokens issued to other apps are locked out of the REST API, storage and the other functions (a Supabase OAuth token carries the whole account; scopes do not limit tables), and a consent page exists. Adult accounts only. |
| `ZAD_MCP_OFFERS` | Edge (`zad-mcp/mcp.ts`) | `=== "1"` | OFF | `ZAD_MCP=1`, plus written confirmation from the affiliate network that links may be shown inside outside assistants. |
| `ZAD_CROWD_RESTOCK` | Edge (`zad-brain/familyAwareWiring.ts`) | `=== "1"` | OFF | `ZAD_AWARE=1` + `ZAD_ATTENTION_CAP=1`, `zad_restock_observations` + `zad_crowd_price_index` + `zad_crowd_optouts`; enforces `>= 3` distinct households (`homeMap`), skips opt-outs/minors/health. |
| `ZAD_OR_MILP` | Edge (`_shared/or/familyMilp.ts`) | `=== "1"` | OFF | `ZAD_FAMILY_MESH=1`; `familyMilp_test.ts` green. Falls back to the rule-based plan when no better exact solution is proven. |
| `ZAD_MUSE_SCOUT` | Edge (`zad-scout/scout.ts`) | `=== "1"` | OFF | BLOCKED until the owner reads Muse's consumer terms and tries one real connection. Needs `ZAD_SCOUT_SECRET` (bearer secret, random), migration `20261233170000` applied, `scout_test.ts` green. Offers enter `zad_deals` as `scout` only after the store page shows the exact price. |
| `ZAD_SCOUT_SECRET` | Edge secret (`zad-scout`) | non-empty | OFF (unset) | Same block as `ZAD_MUSE_SCOUT`. Never logged. |
| `ZAD_HYBRID_MEMORY` | Edge (`zad-brain/hybridMemoryWiring.ts`, `index.ts`) | `=== "1"` | OFF | `zad_or_measurements` baseline via `flagCompare.ts` (`EMBED_MODEL = gemini-embedding-001` quota verified). |
| `ZAD_FACT_INFERENCE` | Edge (`zad-brain/factCheckIn.ts`, `factCycles.ts`, `restockJudge.ts`, `voiceMoments.ts`, `zad-telegram-bot`) | `=== "1"` | OFF | `zad_member_trait_facts` / `zad_member_trait_verdicts` / `zad_member_trait_consent` (`20261205200000`), `ZAD_ATTENTION_CAP=1`. |
| `ZAD_MEMORY_PROPOSAL` | Status Check | *Not wired in current codebase* | N/A | Currently not referenced in `supabase/functions/` or `zad_flutter/lib/`. Use `zad_memory_pending` (sensitive confirmation flow) + `ZAD_HYBRID_MEMORY` / `ZAD_FACT_INFERENCE` instead until a dedicated proposal flag is introduced. |
| `reactions` | DB (`public.zad_kill_switches`) | `key = 'reactions' AND enabled = true` | OFF | Migrations `20261123150000_job_queue.sql` & `20261232070000_reactions.sql` (`zad_reaction_queue`, `zad_reactions_run()`). |
| `ZAD_NATIVE_ALARM` | Edge + Flutter (`nativeAlarm.ts`, `zad_flutter/lib/shared/alerts/data/native_alarm.dart`) | Edge `=== "1"`, Flutter `bool.fromEnvironment` | OFF | Android `SET_ALARM` receiver shipped in APK; keep Edge `0` until minimum app version supports native alarm payload. |
| `ZAD_FAMILY_MESH` | Edge (`execFamilyRelay.ts`, `_shared/familyAgentMesh.ts`) | `=== "1"` | OFF | Holds a hurtful relay message and offers a calmer wording; the sender chooses. Also opens `plan_family_day` (`familyDayTool.ts`): reads the caller's own appointments and the house driver's trips for one day, says what clashes and suggests an order; it changes nothing. It keeps outings out of the caller's own sleep and dose times, the children's lessons (admin only), and another adult's sleep only if that adult turned on `share_rest`. |
| `ZAD_TRAVEL_COMPARE` | Edge (`zad-brain/travelCompareTool.ts`, `specialists.ts`) | `"1"` / `"true"` | OFF | `compare_travel` ranks travel offers the customer typed or photographed, by all-in total; no live prices, no booking; blocked for child accounts; `travelCompareTool_test.ts` green |
| `ZAD_ROUTINE_DELEGATION` | Edge (`zad-brain/routineDelegationTool.ts`, `_shared/routineDelegation.ts`, `specialists.ts`, hourly `run_wake_suggestions`) | `"1"` / `"true"` | OFF | `delegate_routine` create/list/stop for daily or weekly shopping items only (max 5 rules, 10 items); hourly runner adds items once per rule, item and local day through `zad_commit_intent` and sends one line via the attention cap; blocked for child accounts; needs migration 20261233050000 applied; `routineDelegationTool_test.ts` green |
| `ZAD_FAMILY_THANKS` | Edge (`zad-brain/voiceMoments.ts`) | `=== "1"` | OFF | The greeting before the weekend names one member who finished 3+ chores that week. Never the reader, never the same person two weeks running. |
| `ZAD_NEW_NAV` | Flutter (`zad_flutter/lib/shared/navigation/new_nav.dart`) | `bool.fromEnvironment('ZAD_NEW_NAV')` | OFF (in-app toggle also exists in `device` box) | Cloud build via `--dart-define=ZAD_NEW_NAV=true` in `.github/workflows/`; QA visual check on 4-tab layout. |
| Google Credit Budget Guard | DB + Edge (`20261233030000_google_budget_guard.sql`, `_shared/budgetGuard.ts`, `zad-brain/budgetGuard.ts`) | Atomic RPC `zad_google_budget_take` + `zad_google_budget_status` | **ALWAYS ON ($38.50 hard cap per month)** | Enforces `$38.50` of a `$40.00` monthly budget, owner decision 27/12/2026 (`google_pharmacy_paid=$1.50`, `google_maps_paid=$32.00`, `google_tts_paid=$1.00`, `google_llm_emergency=$4.00` per UTC month, `20261234100000_google_budget_monthly.sql`); free-first routing (10 Gemini + 10 Groq) and Rewarded Ad gate with explicit Family Care exemption; nearby shops have no Rewarded Ad gate (10 per account and 150 per app a day). |
| `ZAD_SOUL` | Edge (`zad-brain/houseSoul.ts`) | `=== "1"` | OFF | Customer sees: reply length and tone follow the message and the hour, plus a short house-story line. Wired: `zad-brain/index.ts:2848`. Prerequisites: None stated in code. |
| `ZAD_LAYERED_SOLVE` | Edge (`zad-brain/layeredWiring.ts`) | `"1"`, `"true"` or `"on"` | OFF | Customer sees: the "what to buy on this budget" answer uses the three-layer plan. Wired: `zad-brain/execHouseholdLookups.ts:722` (via `choosePlan`). Prerequisites: None stated in code; any error falls back to the old `planOnBudget`. |
| `ZAD_DECISION_CARD` | Edge (`zad-brain/decisionWiring.ts`) | `=== "1"` | OFF | Customer sees: the proactive suggestion becomes a decision card instead of one line ending in "تحب نرتّبها؟". Wired: `zad-brain/awareWiring.ts:566`, reached from `runAware` (`awareWiring.ts:852`). Prerequisites: `ZAD_AWARE=1` (`zad-brain/index.ts:5095`) and the hourly `run_wake_suggestions` cron, because the path only runs inside `runAware`. |
| `ZAD_OPTION_IMPACT` | Edge (`zad-brain/decisionWiring.ts`) | `=== "1"` | OFF | Customer sees: schedule-clash alternatives get cost and time impact lines. Wired: `zad-brain/awareWiring.ts:469` (inside `buildCandidates`, called at `awareWiring.ts:850`). Prerequisites: same as `ZAD_DECISION_CARD` (`ZAD_AWARE=1` and `run_wake_suggestions`). |
| `ZAD_CITY_CONTEXT` | Edge (`zad-brain/decisionWiring.ts`) | `=== "1"` | OFF | Customer sees: at most one line when the city changes or a new trip starts (no coordinates). Wired: `zad-brain/awareWiring.ts:810`. Prerequisites: same `ZAD_AWARE=1` and `run_wake_suggestions` path; reads `zad_customer_profile.city` and `zad_user_city`. |
| `ZAD_ASK_UNSURE` | Edge (`zad-brain/askWhenUnsure.ts`) | `=== "1"` | OFF | Customer sees: at most one clarifying question about an unexplained balance gap, a spending spike or a missed routine, not repeated for 7 days. Wired: `zad-brain/awareWiring.ts:781`. Prerequisites: same `ZAD_AWARE=1` and `run_wake_suggestions` path; reads `zad_memory` (scope `unsure_resolved`). |
| `ZAD_UNEXPLAINED_REPLAN` | Edge (`zad-brain/unexplainedReplan.ts`) | `=== "1"` | OFF | Customer sees: one question about an unexplained balance or spending difference, with a replan suggestion; no money write happens without explicit approval. Wired: `zad-brain/awareWiring.ts:793` (`unexplainedReplanCandidate` at `awareWiring.ts:798`). Prerequisites: same `ZAD_AWARE=1` and `run_wake_suggestions` path; reads `zad_memory`. |
| `ZAD_WEEKLY_PREDICT` | Edge (`zad-brain/weeklyPredictor.ts`) | `=== "1"` | OFF | Customer sees: a weekly push with predicted stockouts, rising bills, broken routines and at most one fresh idea. Wired: `zad-brain/index.ts:5111` (`runWeeklyPredictor` at `index.ts:5114`). Prerequisites: runs in the hourly `run_wake_suggestions` action; calls RPC `zad_active_user_ids`; optional: `ZAD_ATTENTION_CAP` changes the daily cap (`weeklyPredictor.ts:552`). |
| `ZAD_GROUNDED_SEARCH` | Edge (`zad-core-intelligence/paidSearch.ts`) | `"paid"` (needs `ZAD_SEARCH_KEY`) or `"on"` (free key pool) | OFF | Customer sees: questions about recent facts get Google-grounded web answers. Wired: `zad-core-intelligence/index.ts:1563` (via `currentGroundingPlan`, line 1547). Prerequisites: `paid` needs `ZAD_SEARCH_KEY` (`paidSearchKey`); `on` needs the free Gemini keys; with neither, the plan is null. |
| `ZAD_VALUE_INVITE` | Edge (`zad-invite-card/index.ts`) | `=== "1"` (otherwise 404 `feature_disabled`) | OFF | Customer sees: an invited staff member gets a preview card to approve or decline a trip before full signup. Wired: `zad-invite-card/index.ts:194` (the function's own handler). Prerequisites: migration `20261233040000_value_first_invite.sql` (RPCs `zad_invite_card_preview` and `zad_invite_card_respond`). |
| `ZAD_SSV_ONLY_ADS` | Edge (`_shared/ssvAdPolicy.ts`, read by `zad-brain/entitlement.ts` and `zad-telegram-bot/entitlement.ts`) | `"1"` or `"true"` | OFF | Wired by #1305 for the ad invitation only. Customer sees: the "watch an ad" invitation starts with an ad label, and it is left out for minors and, in the app chat, for family-care messages. The check that refuses a reward without a verified SSV receipt (`SsvReceiptProof`) still has no caller. |
| `ZAD_DEALS_AGGREGATOR` | Edge (`_shared/legalDealsConnector.ts`) | `"1"` or `"true"` | OFF | Not wired: no caller, enabling does nothing. Customer sees: nothing. Code states: only the three allowlisted feeds; the Amazon feed requires the owner tag. |
| `ZAD_OFFICIAL_TRENDS` | Edge (`_shared/officialTrends.ts`) | `"1"` or `"true"` | OFF | Not wired: no caller, enabling does nothing. Customer sees: nothing. Code states: needs `YOUTUBE_DATA_API_KEY` or `INSTAGRAM_GRAPH_TOKEN` (plus `INSTAGRAM_BUSINESS_ACCOUNT_ID` for Instagram); without them it returns an empty list. |
| `ZAD_HARD_LIMITS` | Edge (`_shared/usageLimits.ts`) | `"1"` or `"true"` | OFF | Not wired: no caller, enabling does nothing. Customer sees: nothing. Code states: reads `zad_usage_ledger` (`20261232000100_usage_ledger.sql`) and RPC `zad_check_member_limit`; routine spend logging and Family Care are exempt. |
| `family_council` | DB (`public.zad_server_flags`) | `enabled = true` for key `family_council` | OFF (row inserted `false`) | Customer sees: the family council card on the family screen. Wired: `zad_flutter/lib/shared/family/data/council_remote.dart:181` (reads `zad_council_state`; the payload carries the flag, `20261233070000_family_council_loop.sql:246`). Prerequisites: migration `20261233070000_family_council_loop.sql` applied; cron `zad-council-tick` (scheduled in that migration) for automatic lock and follow-up. |
| `family_mesh` | DB (`public.zad_server_flags`) | `enabled = true` for key `family_mesh` | OFF (row inserted `false`) | Customer sees: the "send to the other parent" button in the custody card, one per child with an approved schedule. Wired: `zad_flutter/lib/shared/family/data/custody_remote.dart` (`can_message` in `zad_custody_view`, `20261233160000_custody_message_flag.sql`). Turn it on together with the env flag `ZAD_FAMILY_MESH` (the server tool `message_coparent` reads the env flag). |
| `multi_household` | DB (`public.zad_server_flags`) | `zad_flag('multi_household')` true, i.e. `enabled = true` for key `multi_household` | OFF (row inserted `false`) | Customer sees: a person can create or join a second household instead of getting `already_in_family`. Wired: `supabase/migrations/20261232060000_multi_household.sql:117` (`zad_create_family`), `:119` (`zad_join_family`), `:121` (`zad_family_join_decide`). Prerequisites: None stated in code beyond that migration applied. |
| `household_shopping` | DB (`public.zad_server_flags`) | `enabled = true` for key `household_shopping` | ON (row set `true` by `20261232210000_household_shopping_on.sql`) | Customer sees: the household shopping list is on in the shopping screen. Wired: `zad_flutter/lib/features/inventory/presentation/shopping_list_view.dart:304` (via `household_shopping_flag.dart`). Prerequisites: None stated in code; the migration's rollback sets it `false`. |
| Other Runtime Flags | Edge (`zad-brain/*`, `zad-core-intelligence/*`, `zad-trending-pages/*`) | `=== "1"` | OFF (except `ZAD_TOUR=true` in Flutter) | `ZAD_FAMILY_DIGEST`, `ZAD_FAMILY_MEETING`, `ZAD_WAKE_SUGGEST`, `ZAD_BANDIT_TONE`, `ZAD_MEMBER_GOALS`, `ZAD_PRIORITY_PLAN`, `ZAD_BUY_TALK`, `ZAD_MONTH_END`, `ZAD_TRAVEL_KIT`, `ZAD_TWIN_FORECAST`, `ZAD_RECURRING_BILLS`, `ZAD_SEASONAL_BILLS`, `ZAD_CALIBRATED_TSB`, `ZAD_WEB_PICK`, `ZAD_BANK_WATCH`, `ZAD_TRENDING_SCRAPE`. |

---

## 2. Safe Activation Order (Phased Rollout)

Activate flags **one phase at a time**, waiting at least **24 hours** (or one full cron cycle) with clean telemetry before advancing.

### Phase 0 — Guardrails & Token Diet (Zero User-Visible Disruption)
1. **`ZAD_ATTENTION_CAP=1`** — Enforces the daily push ceiling (`6` non-critical notifications/day) and holds overflow for evening digest before any new proactive flags turn on.
2. **`ZAD_ONDEMAND_PROMPT=1`** — Shrinks per-turn prompt size & defers edit/delete tools until requested.
3. **`ZAD_INTENT_ROUTER=1`** — Adds fast Groq intent classification (`1200ms` timeout, zero impact on fallback if Groq errors).

### Phase 1 — In-Turn UX Enhancements
4. **`ZAD_ONE_CARD=1`** — Collapses multi-write turns (`>= 2` of `log_transaction`, `add_shopping_item`, `add_appointment`, `add_inventory_item`) into a single confirmation card.
5. **`ZAD_HYBRID_MEMORY=1`** — Enables RRF semantic + lexical memory retrieval (only after checking `zad_or_measurements` latency/hit-rate).
6. **`ZAD_AFFILIATE_BASKET=1`** — Enables `build_affiliate_basket` (owner-tagged Amazon links + DB-approved `zad_affiliate_offers` SHEIN links + AR/EN/TR affiliate disclosure, adult accounts only).

### Phase 2 — Proactive Cron Loops (Requires Phase 0 Active)
7. **`ZAD_STOCK_ASK=1`** — Runs inside `family-morning-digest` cron for perishables added 3–4 days ago without observations.
8. **`ZAD_AWARE=1`** — Activates `awareWiring` + `familyAwareWiring` inside hourly `run_wake_suggestions` cron (max 1 line/user/20h).
9. **`ZAD_CROWD_RESTOCK=1`** — Activates crowd restock & neighbor price-drop alerts inside `runFamilyAware` (`>= 3` distinct households, skips `zad_crowd_optouts`, minors, and health/pharmacy).
10. **`ZAD_WEATHER_ALERTS=1`** — Activates 15-min/hourly Open-Meteo checks inside `processDueAgentTasks` (max 25 users/run, 6h dedupe).
11. **`reactions` (`zad_kill_switches`)** — Enables event-driven parent notifications from `zad_reaction_queue`.

### Phase 3 — Sensitive Health & Inference Loops
12. **`ZAD_CARE_PLANS=1`** — Enables chronic-care check-in prompts (`zad_health_context` + `zad_care_checks`) for adult accounts only.
13. **`ZAD_FACT_INFERENCE=1`** — Enables inferred member trait prompts & confirmed cycle rates (`restock_cycle:`).

### Phase 4 — Client Build Flags (Requires Coordinated App Release)
14. **`ZAD_NEW_NAV`** — Enable in CI release workflow (`--dart-define=ZAD_NEW_NAV=true`) after in-app beta toggle soak.
15. **`ZAD_NATIVE_ALARM`** — Ship Flutter APK with `ZAD_NATIVE_ALARM=true` first, then enable `ZAD_NATIVE_ALARM=1` on Edge Functions only once older app versions age out.

---

## 3. Supabase CLI & SQL Activation Commands

> Edge Function secrets apply globally to all deployed functions in the project and take effect on the next isolate cold-start / redeploy.

```bash
# Phase 0: Guardrails & routing
supabase secrets set \
  ZAD_ATTENTION_CAP=1 \
  ZAD_ONDEMAND_PROMPT=1 \
  ZAD_INTENT_ROUTER=1

# Phase 1: In-turn UX & memory
supabase secrets set \
  ZAD_ONE_CARD=1 \
  ZAD_HYBRID_MEMORY=1 \
  ZAD_AFFILIATE_BASKET=1

# Phase 2: Proactive cron loops
supabase secrets set \
  ZAD_STOCK_ASK=1 \
  ZAD_AWARE=1 \
  ZAD_CROWD_RESTOCK=1 \
  ZAD_WEATHER_ALERTS=1

# Phase 3: Health & trait inference
supabase secrets set \
  ZAD_CARE_PLANS=1 \
  ZAD_FACT_INFERENCE=1
```

Activate DB kill-switch `reactions` (via SQL editor or `psql` with service role):
```sql
insert into public.zad_kill_switches (key, enabled, reason, updated_at)
values ('reactions', true, 'Wave 4 phased rollout', now())
on conflict (key) do update
  set enabled = excluded.enabled,
      reason = excluded.reason,
      updated_at = now();
```

Flutter cloud build flags (passed in `.github/workflows/*.yml` `flutter build` step):
```bash
flutter build appbundle --release \
  --dart-define=ZAD_NEW_NAV=true \
  --dart-define=ZAD_NATIVE_ALARM=true
```

---

## 4. Telemetry & Quota Checks (Run Before Advancing Phases)

Check Supabase Edge Function logs (`zad-brain`) and run these SQL health checks:

```sql
-- 1. Brain error rate, duration & specialist routing (last 24h)
select
  trigger,
  coalesce(specialist, 'general') as specialist,
  count(*) as runs,
  count(*) filter (where error is not null) as errors,
  round(avg(extract(epoch from (finished_at - started_at)) * 1000)) as avg_ms,
  round(avg(coalesce(input_tokens, 0) + coalesce(output_tokens, 0))) as avg_tokens
from public.zad_brain_runs
where started_at >= now() - interval '24 hours'
group by 1, 2
order by runs desc;

-- 2. Attention cap & aware/stock/digest send volume (last 24h)
select
  left(channel, 16) as channel_prefix,
  count(*) as total,
  count(*) filter (where held) as held_count,
  count(*) filter (where critical) as critical_count
from public.zad_attention_sends
where sent_at >= now() - interval '24 hours'
group by 1
order by total desc;

-- 3. Guard rejections (detect validator/tool regressions or child-boundary hits)
select
  kind,
  count(*) as rejections
from public.zad_guard_events
where created_at >= now() - interval '24 hours'
group by 1
order by rejections desc
limit 20;

-- 4. Weather alert moments & reaction queue backlog
select moment, status, count(*)
from public.zad_voice_moments
where created_at >= now() - interval '24 hours'
group by 1, 2;

select status, count(*) as queue_count
from public.zad_reaction_queue
group by 1;

-- 5. Google credit budget guard buckets & remaining headroom ($9.00 hard ceiling)
select * from public.zad_google_budget_status();
```

### Quota & Latency Gates
- **`ZAD_INTENT_ROUTER=1`**: Verify `[intent_router]` log lines show `< 1200ms` and Groq `429` rate stays `< 2%`.
- **`ZAD_HYBRID_MEMORY=1`**: Verify `gemini-embedding-001` quota usage stays within `GEMINI_KEY_POOL` daily budget and `zad_or_measurements` shows no regression.
- **`ZAD_WEATHER_ALERTS=1`**: Confirm `[weather_drift]` Open-Meteo timeouts stay `< 5%` (`DRIFT_MAX_USERS_PER_RUN = 25`).
- **`ZAD_CARE_PLANS=1`**: Verify `zad_guard_events` shows zero `glucoseGuard` violations and `zad_care_checks` never leaks to minor or sibling accounts.

---

## 5. Instant Rollback Commands

All Edge flags fail safe to the pre-flag behavior immediately upon unsetting (or setting to `0`).

```bash
# Instant rollback of individual Edge flags (example: proactive loops)
supabase secrets set ZAD_AWARE=0 ZAD_CROWD_RESTOCK=0 ZAD_WEATHER_ALERTS=0 ZAD_STOCK_ASK=0

# Instant rollback of routing & in-turn UX flags
supabase secrets set ZAD_INTENT_ROUTER=0 ZAD_ONE_CARD=0 ZAD_ONDEMAND_PROMPT=0 ZAD_AFFILIATE_BASKET=0

# Instant rollback of health, memory & native alarm flags
supabase secrets set ZAD_CARE_PLANS=0 ZAD_HYBRID_MEMORY=0 ZAD_FACT_INFERENCE=0 ZAD_NATIVE_ALARM=0

# Or completely remove flags from Edge environment:
supabase secrets unset \
  ZAD_AWARE ZAD_CROWD_RESTOCK ZAD_AFFILIATE_BASKET ZAD_INTENT_ROUTER ZAD_ONE_CARD ZAD_CARE_PLANS \
  ZAD_WEATHER_ALERTS ZAD_STOCK_ASK ZAD_HYBRID_MEMORY ZAD_FACT_INFERENCE
```

Instant rollback of DB kill-switches:
```sql
-- Disable reactions immediately
update public.zad_kill_switches
set enabled = false, reason = 'rollback', updated_at = now()
where key = 'reactions';

-- Emergency global proactive pause (if job queue exists)
insert into public.zad_kill_switches (key, enabled, reason, updated_at)
values ('pause_all', false, 'emergency rollback', now())
on conflict (key) do update
  set enabled = false, reason = excluded.reason, updated_at = now();
```

Instant rollback of Flutter compile-time flags:
- Rebuild via GitHub Actions workflow with `--dart-define=ZAD_NEW_NAV=false` (or omit the `--dart-define`; users who enabled New Nav locally can toggle it off in Settings).

---

## 6. Core Production Flags — Staged Rollout, Canary Criteria & Verification SQL

| Stage | Flag | Canary Criteria (24h Soak) | Verification SQL |
|---|---|---|---|
| 1 | `ZAD_ATTENTION_CAP` | `held` overflow < 15% of sends; 0 critical drops; evening digest (`attention-evening-digest`) delivers cleanly at 20:00 local. | `SELECT left(channel, 16), count(*) AS total, count(*) FILTER (WHERE held) AS held FROM public.zad_attention_sends WHERE sent_at >= now() - interval '24 hours' GROUP BY 1;` |
| 2 | `ZAD_INTENT_ROUTER` | `[intent_router]` p95 < `1200ms`; Groq `429` rate < 2%; `zad_brain_runs` error rate unchanged. | `SELECT trigger, count(*), count(*) FILTER (WHERE error IS NOT NULL) AS errors FROM public.zad_brain_runs WHERE started_at >= now() - interval '24 hours' GROUP BY 1;` |
| 3 | `ZAD_AFFILIATE_BASKET` | 0 `CHILD_BLOCKED_TOOLS` guard hits; AR/EN/TR disclosure present; `affiliate_clicks` telemetry recording. | `SELECT coalesce(source_screen, 'unknown'), count(*) FROM public.affiliate_clicks WHERE clicked_at >= now() - interval '24 hours' GROUP BY 1;` |
| 4 | `ZAD_WAKE_SUGGEST` | `wake-and-aware-hourly` cron (`35 * * * *`) completes < 55s; max 1 wake suggestion/user/20h. | `SELECT jobname, status, start_time, end_time FROM cron.job_run_details jrd JOIN cron.job j ON j.jobid = jrd.jobid WHERE j.jobname = 'wake-and-aware-hourly' ORDER BY start_time DESC LIMIT 10;` |
| 5 | `ZAD_AWARE` | `awareWiring` + `familyAwareWiring` error rate < 1%; `zad_insights` dismissal rate < 30%. | `SELECT kind, status, count(*) FROM public.zad_insights WHERE created_at >= now() - interval '24 hours' GROUP BY 1, 2 ORDER BY 3 DESC;` |
| 6 | `ZAD_CROWD_RESTOCK` | Strictly `>= 3` distinct households; 0 alerts to `zad_crowd_optouts`, minors, or health/pharmacy items. | `SELECT count(*), count(DISTINCT item_name) FROM public.zad_restock_alert_log WHERE created_at >= now() - interval '24 hours';` |
| 7 | `family_council` (DB flag in `public.zad_server_flags`, not an env var; `20261233070000_family_council_loop.sql`) | Council sessions & votes complete without orphan locks; 0 unauthorized minor mutations. | `SELECT status, count(*) FROM public.zad_family_council_sessions WHERE created_at >= now() - interval '24 hours' GROUP BY 1;` |
| 8 | `ZAD_AWAY_COVER` | 0 `zad_away_cover` rows past `returns_at` after the hourly job; 0 rows applied without explicit approval; 0 minor callers. | `SELECT count(*) FILTER (WHERE returns_at < now() - interval '2 hours') AS overdue, count(*) AS open FROM public.zad_away_cover;` |
