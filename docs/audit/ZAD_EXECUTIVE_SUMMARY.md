# ZAD Executive Summary

Date: 2026-12-12. Read-only audit: code on branch `fix/product-images-personalized` plus the live database catalog. Nothing was modified, migrated or deployed. No feature was exercised at runtime, so "working" means "wired end to end in code".

## الخلاصة بالعربي

- **زاد مبني وشغال بدرجة كبيرة، ومش محتاج يتعاد بناؤه.** 251 جدول، و24 edge function، و68 مهمة مجدولة، وكلهم فيهم RLS.
- **لكنه مش «بيت مشترك» لسه.** هو حسابات فردية فوقها طبقة مشاركة: الفلوس والمخزون والمواعيد ملك شخص، ومعظم الجداول مربوطة بالشخص مش بالعيلة.
- **أخطر حاجة:** الطفل يقدر يخرج من العيلة فيتشال عنه الحجب، والانضمام بالكود بيدخّله كبالغ، وأي عضو يقدر يبعت إشعار لعضو تاني باسم البوت.
- **قبل أي دمج:** غيّر أرقام الـmigrationين الجداد، وماتشحنش مكافأة الإعلان البديلة بشكلها الحالي.
- **الترتيب المقترح:** (1) قفل ثغرات العيلة والتكرار، (2) توحيد «الشخص»، (3) كل كتابة تعدّي من الباب، (4) أحداث وإشعارات بين المميزات.

## Verdict

The foundations for a Family Operating System already exist: a single write door (`zad_commit_intent`), an event ledger (`zad_events`), a unified brain with tools and confirmation, a moments/notification pipeline, and family sharing with consent. The work is to **close trust gaps and connect what exists**, not to replace the stack.

## Gap classification

| Class | Items |
|---|---|
| Existing and working (in code) | Write door and undo; pantry to shopping flow; money entry and confirmation cards; bank notification and receipt pipelines; medicine reminders; voice/chat agent with tools; family chat; billing and entitlements; account deletion |
| Existing but incomplete | Single-family membership; household links between two homes; offline failure reporting; child restrictions; eval coverage; event ledger coverage |
| Existing but disconnected | `BrainHealth` and `MemoryGraph` screens; orphan widgets; `get-user-deals`; job-queue RPCs; `shared_grocery_list`; `zad_dose_log`; chore assignment without notification |
| Existing but unreliable | Invite/join flow; `agent_confirm` retries; bank dedupe; brain queue retries; missed-dose history; floating-point money |
| Missing entirely | Join approval; recorded missed doses; one household-owned data model; family-wide task or request inbox with completion notification (verify against the Family report) |
| Needs architectural redesign | Person identity (account vs member vs home person vs free-text name); ownership of shared household data |
| Needs verification | Runtime behaviour; production flag and secret values; RLS as real roles; a real backup restore; device behaviour |

Scheduled features behind off-by-default flags are listed in the Feature Inventory.

## Recommendations (minimum changes, in order)

| P | Change | Why | Connects | Tables / services | Depends on | Change risk | Expected impact |
|---|---|---|---|---|---|---|---|
| P0 | Renumber the two untracked migrations; commit and push the branch | R1, R20 | Ads, Telegram budget alerts | `supabase/migrations` | none | Low | Unblocks deploys, avoids lost work |
| P0 | Child cannot remove own membership; minor status must not depend only on membership | R2 | Family, money, pharmacy | `family_members` policy, `zad_is_minor_user` | none | Medium: test leave-family for adults | Parental trust and store-policy safety |
| P0 | Join creates a pending request that an admin approves, with member type chosen then; bind pending invites to a person | R3, R9, R10 | Onboarding, sharing, pharmacy | `zad_join_family`, `family_pending_invites`, join screen | P0 child rule | Medium: changes onboarding UX (owner decision) | Prevents strangers or children being treated as adults |
| P0 | Restrict cross-member notifications to server functions | R4 | Notifications, Telegram | `app_notifications` policy, app callers | find app callers first | Low | Removes in-home impersonation |
| P0 | Hold the ad fallback until it has a server-verifiable signal or a strict cap | R5 | Ads, quotas | `ad_reward_fallback` | owner decision | Low | Protects model cost and ad revenue |
| P1 | Require an account for text/search actions and rate-limit them | R6 | All AI text features | `zad-core-intelligence/meter.ts` | check signed-out app flows | Medium | Protects shared model keys |
| P1 | Stable event key for confirmations; time window in bank dedupe | R7, R11 | Chat, Telegram, bank | app `agent_remote.dart`, `handleAgentConfirm`, ingest | none | Low | Correct money numbers |
| P1 | No unattended deletes: turn duplicate merge into a proposal | R8 | Brain, transactions | `zad_transaction_proposals` | none | Low | Trust in the ledger |
| P1 | Record missed doses once, from the reminder job | R12 | Pharmacy, family escalation, insights | `zad_pharmacy_doses`, `zad_enqueue_missed_doses` | none | Medium | Real adherence history |
| P2 | Route remaining direct app writes through the door | R13 | Shopping, pharmacy, inventory, events | `zad_commit_my_intent`, outbox | per-domain intents | Medium | Every change becomes an event other features can use |
| P2 | Surface failed offline writes on every screen; drain the brain queue | R14, R16 | All write screens, brain | outbox, `zad_brain_queue` | none | Low | Fewer silent losses |
| P2 | One "person" reference: make `zad_household_members` the key that medicines, school, spending-for and tasks point to | D3 | Pharmacy, school, chores, money, memory | person columns listed in Database report | design first | High | The real step from individual app to family system |
| P3 | Publish domain events (chore assigned, shared list changed, dose missed) from the ledger into the existing moments pipeline | Features act in isolation | Chores, shopping, pharmacy, chat | `zad_events`, `zad_voice_moments` | P2 writes through door | Medium | Family members see each other's actions |
| P3 | Decide household ownership per domain (inventory and shopping first; money stays private) | D2 | Pantry, list, chef | RLS plus household key | P2 person model | High | Shared home without exposing private money |
| P3 | Cleanup: dead tables and screens, missing migrations, numeric money, indexes and RLS performance | R18, R19, advisors | Maintenance | listed in reports | none | Medium | Lower cost of future change |

## Companion reports

1. ZAD_COMPLETE_FEATURE_INVENTORY.md
2. ZAD_DATABASE_SCHEMA.md
3. ZAD_AI_AGENT_MAP.md
4. ZAD_WORKFLOW_MAP.md
5. ZAD_FAMILY_ECOSYSTEM_AUDIT.md
6. ZAD_INTEGRATION_ARCHITECTURE.md
7. ZAD_TECHNICAL_RISKS.md

## Limits of this audit

No runtime, device or load testing; no role-based RLS tests; secret and flag values not read; external consoles (Play, AdMob, Google Cloud) not checked. Table usage is a text scan. Findings marked "Reported" in the risk register were not independently re-checked. The audited tree includes uncommitted changes, so it can differ from what is deployed.
