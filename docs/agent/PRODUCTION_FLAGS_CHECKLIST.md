# Production Feature Flags Rollout Checklist

> Grounded audit of all runtime Edge Function flags (`Deno.env.get`), database kill-switches (`public.zad_kill_switches`), and Flutter compile-time flags (`--dart-define`). All flags below default to **OFF** unless explicitly noted.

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
| `ZAD_CROWD_RESTOCK` | Edge (`zad-brain/familyAwareWiring.ts`) | `=== "1"` | OFF | `ZAD_AWARE=1` + `ZAD_ATTENTION_CAP=1`, `zad_restock_observations` + `zad_crowd_price_index` + `zad_crowd_optouts`; enforces `>= 3` distinct households (`homeMap`), skips opt-outs/minors/health. |
| `ZAD_HYBRID_MEMORY` | Edge (`zad-brain/hybridMemoryWiring.ts`, `index.ts`) | `=== "1"` | OFF | `zad_or_measurements` baseline via `flagCompare.ts` (`EMBED_MODEL = gemini-embedding-001` quota verified). |
| `ZAD_FACT_INFERENCE` | Edge (`zad-brain/factCheckIn.ts`, `factCycles.ts`, `restockJudge.ts`, `voiceMoments.ts`, `zad-telegram-bot`) | `=== "1"` | OFF | `zad_member_trait_facts` / `zad_member_trait_verdicts` / `zad_member_trait_consent` (`20261205200000`), `ZAD_ATTENTION_CAP=1`. |
| `ZAD_MEMORY_PROPOSAL` | Status Check | *Not wired in current codebase* | N/A | Currently not referenced in `supabase/functions/` or `zad_flutter/lib/`. Use `zad_memory_pending` (sensitive confirmation flow) + `ZAD_HYBRID_MEMORY` / `ZAD_FACT_INFERENCE` instead until a dedicated proposal flag is introduced. |
| `reactions` | DB (`public.zad_kill_switches`) | `key = 'reactions' AND enabled = true` | OFF | Migrations `20261123150000_job_queue.sql` & `20261232070000_reactions.sql` (`zad_reaction_queue`, `zad_reactions_run()`). |
| `ZAD_NATIVE_ALARM` | Edge + Flutter (`nativeAlarm.ts`, `zad_flutter/lib/shared/alerts/data/native_alarm.dart`) | Edge `=== "1"`, Flutter `bool.fromEnvironment` | OFF | Android `SET_ALARM` receiver shipped in APK; keep Edge `0` until minimum app version supports native alarm payload. |
| `ZAD_FAMILY_MESH` | Edge (`execFamilyRelay.ts`, `_shared/familyAgentMesh.ts`) | `=== "1"` | OFF | Holds a hurtful relay message and offers a calmer wording; the sender chooses. Also opens `plan_family_day` (`familyDayTool.ts`): reads the caller's own appointments and the house driver's trips for one day, says what clashes and suggests an order; it changes nothing. |
| `ZAD_TRAVEL_COMPARE` | Edge (`zad-brain/travelCompareTool.ts`, `specialists.ts`) | `"1"` / `"true"` | OFF | `compare_travel` ranks travel offers the customer typed or photographed, by all-in total; no live prices, no booking; blocked for child accounts; `travelCompareTool_test.ts` green |
| `ZAD_ROUTINE_DELEGATION` | Edge (`zad-brain/routineDelegationTool.ts`, `_shared/routineDelegation.ts`, `specialists.ts`, hourly `run_wake_suggestions`) | `"1"` / `"true"` | OFF | `delegate_routine` create/list/stop for daily or weekly shopping items only (max 5 rules, 10 items); hourly runner adds items once per rule, item and local day through `zad_commit_intent` and sends one line via the attention cap; blocked for child accounts; needs migration 20261233050000 applied; `routineDelegationTool_test.ts` green |
| `ZAD_FAMILY_THANKS` | Edge (`zad-brain/voiceMoments.ts`) | `=== "1"` | OFF | The greeting before the weekend names one member who finished 3+ chores that week. Never the reader, never the same person two weeks running. |
| `ZAD_NEW_NAV` | Flutter (`zad_flutter/lib/shared/navigation/new_nav.dart`) | `bool.fromEnvironment('ZAD_NEW_NAV')` | OFF (in-app toggle also exists in `device` box) | Cloud build via `--dart-define=ZAD_NEW_NAV=true` in `.github/workflows/`; QA visual check on 4-tab layout. |
| Google Credit Budget Guard | DB + Edge (`20261233030000_google_budget_guard.sql`, `_shared/budgetGuard.ts`, `zad-brain/budgetGuard.ts`) | Atomic RPC `zad_google_budget_take` + `zad_google_budget_status` | **ALWAYS ON ($9.00 hard cap)** | Enforces `$9.00` ceiling across `$10.00` Google credit (`google_pharmacy_paid=$2.00`, `google_maps_paid=$2.50`, `google_tts_paid=$3.50`, `google_llm_emergency=$1.00`); free-first routing (10 Gemini + 10 Groq) and Rewarded Ad gate with explicit Family Care exemption. |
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
| 7 | `ZAD_FAMILY_COUNCIL` | Council sessions & votes complete without orphan locks; 0 unauthorized minor mutations. | `SELECT status, count(*) FROM public.zad_family_council_sessions WHERE created_at >= now() - interval '24 hours' GROUP BY 1;` |
| 8 | `ZAD_AWAY_COVER` | 0 `zad_away_cover` rows past `returns_at` after the hourly job; 0 rows applied without explicit approval; 0 minor callers. | `SELECT count(*) FILTER (WHERE returns_at < now() - interval '2 hours') AS overdue, count(*) AS open FROM public.zad_away_cover;` |
