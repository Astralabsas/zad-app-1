# ZAD Technical Risks

Date: 2026-12-12. Read-only audit of branch `fix/product-images-personalized` (with uncommitted changes) and the live Supabase catalog. No runtime tests were run and no role-based RLS test was executed.

**Evidence level:** `Verified` = the lead auditor re-checked the live catalog or code. `Reported` = found by an audit agent with file evidence, not independently re-checked.

## 1. Risk register

### Critical: act before the next merge or release

| ID | Risk | Evidence | Level |
|---|---|---|---|
| R1 | Two untracked migrations reuse versions already applied in production (`20261209000100` is `spend_patterns`, `20261209000200` is `member_tastes`). `db push` in CI can fail or never apply the new files. | `supabase/migrations/`, `supabase_migrations.schema_migrations`, `.github/workflows/edge-functions.yml` | Verified |
| R2 | A child account can delete its own `family_members` row (delete policy allows `user_id = auth.uid()`; the only delete guard is "last admin"). `zad_is_minor_user` then stops matching and the minor blocks on money and pharmacy lift. | policy `family_members_delete`; trigger `zad_family_members_guard_delete`; `zad_is_minor_user` | Verified (not exercised with a real account) |
| R3 | Joining by invite code is immediate and always creates an adult `member`; there is no approval step. A child who joins this way is treated as an adult. | `zad_join_family` | Verified |
| R4 | Any family member may insert an `app_notifications` row for another member, and a trigger forwards it to Telegram as the ZAD bot (impersonation of the app inside a household). | policy `notify_self_or_family_member`; `trigger_notify_telegram_on_app_notification` | Verified |
| R5 | Uncommitted `ad_reward_fallback` grants a reward with no proof an ad was shown; duplicate protection depends on a client-sent `expected_ads_today`, which may be omitted. Bounded only by the limits inside `zad_ad_reward_grant`. Do not ship as is. | `zad-brain/index.ts:5444`; `20261209000100_ad_reward_fallback.sql` | Verified |

### High

| ID | Risk | Evidence | Level |
|---|---|---|---|
| R6 | In `zad-core-intelligence`, actions with no charge kind (e.g. `family_assistant`, `web_search`, `estimate_price`) run with only the public anon key and with no per-user rate limit. They use shared model/search keys. | `index.ts` `Deno.serve` wrapper (`meter.kind ? 401 : handle(req)`); `meter.ts` | Verified at the gate; per-action internal guards not fully reviewed |
| R7 | `agent_confirm` builds no stable event key (`runId: null`, no `eventKey`), so `intentKey` falls back to a random UUID. A retried confirmation can write twice, including money. | `zad-brain/index.ts` `handleAgentConfirm`; `commitIntent.ts` `intentKey` | Verified |
| R8 | The unattended daily analyst may call `merge_duplicate_expense`, whose validator always passes; it deletes a transaction. Undo and trash exist, but no user approval. | `validators.ts:1382`; `execShoppingBudget.ts` | Verified |
| R9 | Pending invite traits (kind, birth year) are applied to whoever joins next, not to the intended person. | trigger `zad_family_members_use_pending_invite` | Verified |
| R10 | Medicines marked non-private are readable by other adults of the family by default; combined with R3 this widens who can read them. | policy `family_adults_read_pharmacy` | Verified |
| R11 | Bank notification dedupe has no time component: an identical second message can be dropped. | `notificationIngest.ts:303` | Reported |

### Medium

| ID | Risk | Evidence | Level |
|---|---|---|---|
| R12 | Nothing writes `status='missed'` to doses, yet views read it. Missed doses cannot be shown from history. | `zad_pharmacy_doses` writers | Verified (no SQL function inserts it) |
| R13 | The app writes shopping, pharmacy and some inventory/profile data directly, bypassing the write door, so `zad_events` is not a complete history. | see Integration report | Reported |
| R14 | Failed offline writes are surfaced only on the appointments screen. | `appointments_screen.dart:870` | Reported |
| R15 | Child block list omits `log_cash_spend`, `log_cash_withdrawal`, `allocate_income`; the database door has no child check either. Affects the child's own ledger. | `validators.ts` `CHILD_BLOCKED_TOOLS` | Verified for the two cash tools |
| R16 | Queued daily/event brain runs are inserted into `zad_brain_queue` but the only drain filters on the Telegram retry trigger. | `zad-brain/index.ts:5571`; `zad-telegram-bot/index.ts:1540` | Verified |
| R17 | Nightly jobs cap users (dream `limit(50)` unordered, daily brain `limit(500)`): silent partial coverage as users grow. | `zad-brain/index.ts` ~4818, ~4884 | Reported |
| R18 | Some live SQL functions are not defined in repo migrations (`zad_cycle_window`, `zad_monthly_spend`, `zad_detect_obligations`, `zad_candidate_cycle_start`): a rebuild from the repo would differ from production. | live catalog vs migrations | Reported; name search found no `create function` line |
| R19 | Money in floating point, dates in `text`, missing FKs (see Database report D8-D11). | catalog | Verified |
| R20 | Uncommitted work (~40 files) exists only in one Codespace. | `git status` | Verified |
| R21 | Billing webhook secret is accepted in the URL query string, which can end up in request logs. | `zad-billing-webhook/index.ts:103` | Verified |

### Low

- `avatars`, `zad-flyers`, `public-docs` buckets are public (write access is owner-scoped).
- Leaked-password protection is off (needs a paid Supabase plan).
- 8 functions have a mutable `search_path` (none is SECURITY DEFINER).
- Performance advisor: 55 unindexed foreign keys, 54 RLS policies re-evaluating `auth.*` per row, 16 multiple permissive policies, 1 duplicate index, 32 unused indexes.
- Very large source files (`zad-brain/index.ts` ~5,800 lines; telegram bot ~4,600; core intelligence ~4,400) raise change risk.

## 2. Reliability and performance audit

| Area | What exists | Gap |
|---|---|---|
| Error handling | Typed refusal codes at the write door, `zad_guard_events`, admin ops alerts | Offline failures mostly invisible to the user (R14) |
| Retries | Outbox in the app, Telegram retry queue, urgent-moment retry | Daily/event queue not drained (R16) |
| Idempotency | `client_event_id` on the door, `zad_charge_once`, Telegram update dedupe, dose unique index | R7, R11 |
| Logging / tracing | `agent_logs`, `zad_round_trace`, trace ids, Sentry in Flutter | Events incomplete (R13) |
| Monitoring | Health watchdog, `ops_alert` every 15 min, founder watch, search health | 2 HTTP 500 responses out of 66 recent cron calls; cause not investigated |
| Background processing | 68 cron jobs, all HTTP ones read secrets from the vault helper; no failed runs in the last 7 days | R16, R17 |
| Caching | Model response, weather, price, dish image, page preview caches | No review of invalidation |
| Rate limiting | Turn gate, rate gate, quotas, key pools | R6 |
| Database performance | Small data volume today | Advisor items above will matter with growth |
| API performance | Stage timing and voice latency docs | Not measured in this audit |
| Hallucination controls | Confirm cards for money, validators, "numbers need a source" rule, glucose guard, receipt total check | Free-text answers are not automatically checked; tool results that the model narrates are trusted |
| Agent evaluation | Nightly/weekly eval (`zad_eval_nights`, `zad_eval_results`), bank parser eval | Coverage of the full tool set not verified |
| Data validation | Door validators and DB CHECK constraints | Direct writes rely on RLS and CHECK only |
| Backup / recovery | Nightly encrypted dump to a CI artifact, 7-day retention, decrypt test (`db-backup.yml`) | No point-in-time recovery; whether the run is currently green and a real restore were not verified; storage files are not in the dump as far as the doc describes |

## 3. What was checked and held up

- RLS is enabled on every `public` table.
- All views use `security_invoker=true`.
- Only 4 SECURITY DEFINER functions callable by signed-in users lack a direct `auth.*` reference; each delegates the check to a helper or returns public-style data.
- Only 2 definer functions are executable by `anon`, both trigger functions.
- A member cannot change their own role, family or balance (triggers).
- Family chat storage paths are scoped to family and uploader.
- Cron commands contain no literal JWT.
