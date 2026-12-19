# Muse AI Trends & Zad Family Agent-to-Agent Mesh + Native Clock Control
# توجهات وكيل Muse وشبكة وكلاء العيلة والتحكم في منبّه وتايمر الموبايل

> **Status:** Foundation slice (all new feature flags **OFF by default**: `ZAD_FAMILY_MESH=0`, `ZAD_NATIVE_ALARM=0`).

---

## 1. Research Highlights: "Muse" AI Agent & 2025–2026 Personal Agent Trends

### What Meta's "Muse" Agent (2026) & Smart-Wake Ecosystems Show
1. **Goal-to-Action Proactive Execution (not passive chat):**
   - Meta's **Muse** personal AI agent turns ongoing user goals into multi-step background workflows across messaging (WhatsApp), iOS/Android, desktop, and wearables (*Muse Charm*, AI glasses).
   - **Takeaway for Zad:** Instead of waiting for every family member to manually coordinate, Zad should detect household events (doctor visit, exam, lesson, outing) and ask the caretaker **one concise binding question** with immediate action chips.
2. **Privilege Isolation & "Sentinel" Human-in-the-Loop Gate:**
   - Muse isolates execution in a **Muse Secure VM** and uses a dedicated **Sentinel** policy layer to enforce read/write boundaries and require explicit human approval before sensitive actions (money, external messages, purchases).
   - **Takeaway for Zad:** A digital home has even sharper trust boundaries than a solo user:
     - Children/minors must **never** override adult finances, medical plans, or alarms.
     - Separated co-parents (`2.7` multi-home) may coordinate **only** shared-child logistics (`child_schedule`, `child_medicine`, `child_school`, `child_driver_trip`) — never private finances or personal memory.
     - Opt-in calm mediation must **never** silently rewrite a partner's words; it proposes a calmer Arabic phrasing for explicit sender approval.
3. **Native Hardware & Gentle Context-Aware Waking:**
   - Both Meta Muse (cross-device triggers) and Interaxon's Muse headband (*Smart Wakeup*) highlight that reminders work best when anchored to native device surfaces (system clock/alarm/timer) while respecting sleep/quiet hours rather than spamming app notifications.
   - **Takeaway for Zad:** Pair Android's native `AlarmClock` intents (`ACTION_SET_ALARM` + `ACTION_SET_TIMER`) with Zad's Quiet Hours (`4.9`) and daily Attention Cap (`4.2`) so every member's own Zad agent delivers handoffs cleanly.

---

## 2. What Zad Already Has (Verified in Repo)

| Capability | Existing Implementation |
| --- | --- |
| **1.14 Native Android `SET_ALARM`** | `supabase/functions/zad-brain/nativeAlarm.ts` (`ZAD_NATIVE_ALARM`, FCM data-only `{action: "SET_NATIVE_ALARM", hour, minute, label, days}`), `zad_flutter/lib/shared/alerts/data/native_alarm.dart`, `MainActivity.kt` (`zad/alarm` MethodChannel -> `AlarmClock.ACTION_SET_ALARM`) |
| **4.26 Family Council** | `supabase/functions/zad-brain/familyCouncil.ts`, `supabase/migrations/20261233000000_family_council_votes.sql` (weighted caregiver merge + minor veto guard) |
| **2.7 Multi-Home & Co-Parenting** | `supabase/migrations/20261232060000_multi_household.sql`, `supabase/migrations/20261206000000_custody_schedule.sql` (`zad_custody_children`, `zad_custody_schedules`) |
| **4.2 Attention Cap & 4.9 Quiet Hours** | `supabase/functions/_shared/attentionCap.ts` (cap 6/day, last 2 slots reserved for high priority), `supabase/functions/_shared/quietReason.ts` |
| **E24 Family Relay & Kinship** | `supabase/functions/_shared/familyRelay.ts` (`resolvePartner`), `supabase/functions/_shared/whoTell.ts` |

---

## 3. What This Slice Adds

### A. Database Schema & RLS — `supabase/migrations/20261233060000_family_agent_mesh.sql`
- Creates `public.zad_agent_handoffs`:
  - Columns: `id`, `family_id`, `from_user_id` (`ON DELETE CASCADE`), `to_user_id` (`ON DELETE CASCADE`), `subject_person_id` (`zad_persons`), `handoff_kind` (`reminder` | `appointment_bind` | `alarm_request` | `calm_relay` | `coparent_sync`), `payload jsonb`, `mediation_suggested_text`, `status` (`pending` | `delivered` | `accepted` | `declined` | `expired`), `cross_home_child_only`, `respects_quiet_hours`, `created_at`, `delivered_at`.
  - Registers `zad_server_flags` key `'family_mesh'` = `false`.
- **Strict RLS + Trigger Guard (`trg_zad_agent_handoffs_guard`):**
  - Only `from_user_id` and `to_user_id` can `SELECT` their own handoffs. Only `service_role` writes.
  - `INSERT` requires same household membership (`family_members`), OR adult co-parents with an active custody schedule, about that schedule's child only, when `cross_home_child_only = true` with child-only domains (`child_schedule`, `child_medicine`, `child_school`, `child_driver_trip`) and no `alarm_request`.
  - Blocks minors from creating `alarm_request` or financial/medical handoffs targeting adults.

### B. Family Agent Mesh Module — `supabase/functions/_shared/familyAgentMesh.ts`
- Feature flag: `ZAD_FAMILY_MESH` (default OFF).
- `buildMemberAgentHandoff`: Resolves target via `resolvePartner`, enforces child-safety & cross-home boundaries, computes delivery plan respecting Quiet Hours (`4.9`) & Attention Cap (`4.2`), and builds the exact `zad_agent_handoffs` record.
- `buildCaretakerBindQuestion`: Generates **one** concise Arabic binding question for the relevant caretaker (e.g., *"أحمد عنده ميعاد دكتور الساعة ٥ — تحبي أفكّره، أظبط له منبه، ولا أبلغ السواق؟"*) with concrete action chips.
- `suggestCalmMediation`: Flags harsh/blaming phrasing and proposes a constructive Arabic rephrase — **never** overwrites `originalText`; always requires explicit sender approval.
- `validateCrossHomeHandoff`: Strict `2.7` co-parenting gate (child schedule/medicine/school/driver-trip only).
- `MemberLifeProfile` + `formatMemberHandoffCopy`: Age-, interest-, and needs-aware tone adaptation (`child`: playful Zado with zero money/health pressure; `teen`: brief respectful non-nagging; `elder`: warm calm voice-first; `adult`: concise 1-line executive card).

### C. Household Multi-Agent OR Conflict & Priority Optimizer — `supabase/functions/_shared/familyOrOptimizer.ts`
- Connected to `familyAgentMesh.ts` behind `ZAD_FAMILY_MESH` (default OFF). Zero I/O, 100% deterministic.
- Priority hierarchy: `emergency_health` (1000) > `fixed_critical` [exam/doctor/flight] (500) > `work_commitment` (200) > `routine_outing` (60).
- `detectFamilyCollisions`: Detects time overlaps, driver/escort capacity collisions, budget headroom overflows, and protected life-block collisions (elder rest/meds, teen exam study).
- `solveFamilyScheduleConflicts` + `scoreFamilyHarmony`: Exact deterministic constraint-satisfaction + weighted priority branch-and-bound search (greedy fallback for >10 tasks) respecting each member's `energyWindow` & `needs`, scoring shared family plans higher when they satisfy multiple members' `interests` within budget, and returning the optimal conflict-free plan + ranked alternative(s) with clear Arabic reasoning (**"الأولى والأصح"**).
- `planToMemberHandoffs`: Converts the winning plan into isolated per-member `zad_agent_handoffs` payloads with age-adapted `formattedCopy` (each member's brain sees **only** their own action; every write/reschedule/spend carries `requiresOneDoorApproval: true`).

### D. Native Clock & Timer Parser — `supabase/functions/_shared/nativeClockAction.ts`
- Reuses `ZAD_NATIVE_ALARM` (default OFF). Zero PII logged.
- Parses natural Arabic (including Eastern Arabic digits, fractions like `٦ ونص`, `٨ إلا ربع`, `ربع ساعة`, `١٠ دقايق`) and English commands into strictly validated:
  - `SET_NATIVE_ALARM` (`hour` 0–23, `minute` 0–59, `label`, ISO `days` 1–7, optional `targetMember` for cross-agent alarm handoff).
  - `SET_NATIVE_TIMER` (`durationSeconds` 1–86400, `label`).
- Serializes to both the exact `zad/alarm` MethodChannel call (`java.util.Calendar` days 1=Sun..7=Sat) and FCM data-only payload.

---

## 4. Tiny Follow-Up Once `flutter-512-54` Merges

To light up `SET_NATIVE_TIMER` end-to-end on Android alongside the existing `SET_NATIVE_ALARM`:

1. **`zad_flutter/android/app/src/main/kotlin/com/aistudio/zad/wrtqvx/MainActivity.kt`** (inside the existing `"zad/alarm"` MethodChannel handler, ~15 lines):
   ```kotlin
   "setTimer" -> {
       val seconds = call.argument<Int>("durationSeconds")
       if (seconds == null || seconds < 1 || seconds > 86400) {
           result.success(false)
           return@setMethodCallHandler
       }
       val intent = Intent(AlarmClock.ACTION_SET_TIMER)
           .putExtra(AlarmClock.EXTRA_LENGTH, seconds)
           .putExtra(AlarmClock.EXTRA_MESSAGE, call.argument<String>("label") ?: "")
           .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
       result.success(
           intent.resolveActivity(packageManager) != null &&
               runCatching { startActivity(intent); true }.getOrDefault(false)
       )
   }
   ```
2. **`zad_flutter/lib/shared/alerts/data/native_alarm.dart`** (~25 lines):
   - Add `kSetNativeTimerAction = 'SET_NATIVE_TIMER'`, `TimerRequest(durationSeconds, label)`, `parseNativeTimer(Map<String, dynamic>)`, and `setNativeTimer(TimerRequest)` invoking `_channel.invokeMethod<bool>('setTimer', {'durationSeconds': ..., 'label': ...})` behind the existing `kNativeAlarmEnabled` flag.
3. **Schema Snapshot (`supabase/functions/_schema/schema.json`)**:
   - Once `20261233060000_family_agent_mesh.sql` is applied to live DB and `zad-brain` wires `.from("zad_agent_handoffs")`, add `zad_agent_handoffs` to `schema.json`.
