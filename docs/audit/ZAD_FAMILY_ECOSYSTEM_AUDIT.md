# ZAD family ecosystem audit (read-only, 2026-12-12)

Basis: working tree + snapshot of live policies/triggers (`tables.json`, `misc.json`). No query was run as any role, so every access statement is derived from policy and function text: **NEEDS-VERIFICATION** at runtime. `mig/` = `supabase/migrations/`, `lib/` = `zad_flutter/lib/`.

## Verdict

**Individual accounts with a sharing layer**, not one shared household.

- Truly shared (keyed by family): pantry, shopping list, chores, family chat, polls, family goals, sinking funds, challenges, suhoor time.
- Everything else is keyed by `user_id` and visible to others only through explicit consent (`zad_family_shares`), an adult-to-adult default (medicines), a guardian rule, or a server RPC.
- People without an account exist only inside the list of the account that typed them.

## Identity model

```mermaid
erDiagram
  AUTH_USERS ||--|| ZAD_USERS : "profile"
  AUTH_USERS ||--o| FAMILY_MEMBERS : "at most one family"
  FAMILY_GROUPS ||--o{ FAMILY_MEMBERS : "has"
  FAMILY_GROUPS ||--o{ FAMILY_PENDING_INVITES : "open invites"
  AUTH_USERS ||--o{ ZAD_HOUSEHOLD_MEMBERS : "private list of persons"
  FAMILY_MEMBERS ||--o{ ZAD_HOUSEHOLD_MEMBERS : "mirrored per viewer"
  FAMILY_GROUPS ||--o{ ZAD_FAMILY_SHARES : "consents"
  FAMILY_GROUPS ||--o{ ZAD_FAMILY_LINKS : "home to home"
  ZAD_FAMILY_LINKS ||--o{ ZAD_CUSTODY_CHILDREN : "custody"
  ZAD_CUSTODY_CHILDREN ||--o{ ZAD_CUSTODY_SCHEDULES : "schedule"
  ZAD_CUSTODY_SCHEDULES ||--o{ ZAD_CUSTODY_DELEGATIONS : "temporary"
  FAMILY_GROUPS {
    uuid id
    text invite_code
    uuid created_by
  }
  FAMILY_MEMBERS {
    uuid id
    uuid family_id
    uuid user_id
    text role "admin member child"
    text member_kind
    int birth_year
    numeric balance
  }
  ZAD_HOUSEHOLD_MEMBERS {
    uuid id
    uuid user_id "owner of the list"
    text kind "self adult child elder"
    uuid family_member_id
    uuid linked_user_id
  }
  ZAD_FAMILY_SHARES {
    uuid owner_id
    uuid viewer_id
    text scope "medicines spending tasks location pantry"
    text status
  }
```

(Link/custody foreign keys are simplified from table and function names; those tables have no client policy.)

## Accounts, invitations, roles

- One family per account: unique index `family_members_one_family_per_user`.
- Create/join through RPCs `zad_create_family`, `zad_join_family` (`mig/20261203110000_family_alias_from_profile.sql:5,40`). Join attempts limited to 10 failures per hour; code rotation `zad_rotate_family_invite_code`.
- Roles: `admin`, `member`, `child`. Triggers block self-promotion, removing the last admin, editing balance, and non-admin limit changes (`mig/20260921130000_...`, `20260921150000_...`).
- Guardian = any `admin` in the child's family (`zad_i_guard`, `mig/20261128190000_visibility_matrix.sql`). There is no specific parent-to-child relation in the access rules.
- Minor = `family_members.role='child'` **or** a household row `kind='child'` linked to the account (`mig/20261128190000_visibility_matrix.sql:31`).

## Serious findings

### F1. A child can remove their own minor restrictions by leaving
`family_members_delete` allows `user_id = auth.uid()` for any role; the delete guard only protects the last admin (`mig/20260921130000_family_membership_through_the_server.sql`). On delete, `zad_family_persons_left` archives the synced household rows (`mig/20261231870000_family_persons.sql`), so `zad_is_minor_user` turns false and the money and pharmacy blocks lift. A manually added household row with `linked_user_id` would still count; whether any code sets that was not established. **NEEDS-VERIFICATION** at runtime, but no guard was found.

### F2. A child who joins by code is treated as an adult
Join inserts `role='member'`. `member_kind='child'` or a birth year does not change the role, and the household sync states this explicitly ("child from role only"). Until an admin changes the role the child has adult access, including other adults' non-private medicines (policy `family_adults_read_pharmacy`). No approval step exists.

### F3. Invite metadata goes to whoever joins first
`zad_family_members_use_pending_invite` takes the oldest open invite of the family, not one tied to the joiner (`mig/20261202030000_family_pending_invites.sql:77`). Kind, birth year and inviter can attach to the wrong person.

### F4. Anyone in the family can speak as the bot
Policy `notify_self_or_family_member` allows inserting `app_notifications` for any family member; non-service inserts are forwarded to that member's Telegram (`mig/20261123160000_bot_speaks_with_notifications.sql:29`).

### F5. Leaving a family strands the leaver's pantry
`zad_inventory.family_id` is set by trigger from membership and only recomputed on write; nothing resets it on leave. The select/update policies then require membership of that family: the leaver loses access to rows they created and the old family keeps them. The shopping list is safe (own-row branch).

### F6. Persons without accounts are not shared
`zad_household_members` RLS is own-rows only, and `zad_sync_family_persons` mirrors only `family_members`. A grandparent or infant added by one parent (`household.person_added`) is invisible to the other parent, with their own memory, goals and preferences.

### F7. Shared writes are broad
Any member, child included, can change or delete family pantry rows and shopping lines (RLS by `family_id`). `sinking_funds` and `seasonal_events` have no minor restriction; `family_goals` allows a child insert (the minor policy covers SELECT only). Any member can change pins, reactions and non-poll/non-request metadata on another's chat message (`chat_messages_update` + `mig/20261129130000_minor_chat_rules.sql`).

## Domain matrix

| Domain | Keyed by | Other adults | Guardian -> child | Minor | Status |
|---|---|---|---|---|---|
| Inventory | user + family_id | full read/write | same | full read/write | WORKING shared (F5) |
| Shopping | user + family_id | full read/write | same | full | WORKING shared; uniqueness per user |
| Money: transactions | user | none by RLS; consented views via RPC; one family total `zad_family_budget_total` | RPC `zad_view_kid_home`, child wallet on `family_members.balance` | blocked (restrictive policy) | WORKING private |
| Debts, obligations, subscriptions, category budgets | user | none | none by RLS | blocked | private, not household |
| Family goals, sinking funds, challenges | family | read/write | same | goals/challenges reads restricted or partial (F7) | WORKING shared |
| Pharmacy | user | non-private visible by default; all with `medicines` share | share rules | fully blocked (read and write) | WORKING |
| Doses | user | only with `medicines` share | share | blocked | "missed" never recorded |
| Glucose / health | user | named viewers (`zad_glucose_viewers`) | by name | RPC rules not reviewed | WORKING by name |
| Appointments | user (+ family_member_id) | none | child-appointment enqueue job exists | own | private |
| Documents | user | none | none | own | private; a family passport list is not possible |
| Maintenance / car | user | none | none | own | private; second adult sees nothing |
| Agent goals / tasks | user | with `tasks` share | yes (`zad_i_guard`) | own goals and tasks | WORKING |
| Memory | user (+ family_id) | rows explicitly shared | family policy | own | WORKING; unshared on leave |
| Member tastes / traits | account-private | only anonymous aggregate (`zad_household_tastes`) | - | - | per account |
| Chores | family | all | all | own assigned only | WORKING; no assignment notification |
| Chat | family | all | all | rules (no pin/poll) | WORKING, polling |
| Location / zones / presence | user | by share | child zones by consent | protected | not reviewed in depth |
| Private space | user, encrypted | none | none | hidden | by design |

## Features

- **Family chat:** `chat_messages` + `zad_family_chat_state/mark/typing_set`, consent table `zad_family_chat_consent`, private bucket `family-chat`, SOS acks. Push by trigger `chat_messages_push`.
- **Shared tasks:** assign, accept/reject, complete with server-paid reward, undo. Gap: no assignee notification (`mig/20261202010000_family_responsibility.sql:182`).
- **Reminders:** per account. Family fan-out exists for missed doses (with `medicines` share), urgent glucose, SOS, zones. No shared reminder or calendar.
- **Family memory:** `zad_memory` is personal with opt-in family share (`mig/20261113060000_memory_family_share.sql`). Facts about account-less persons stay with one account.
- **Per-member preferences:** `zad_item_preferences`, `zad_member_tastes`, `member_id` on inventory and goals, all relative to the writer's own person list; the two parents keep two divergent profiles of the same child.
- **Parent/child:** allowance, spend limits, purchase requests and pause, school timetable, kid home view, weekly `parent-digest` (skips Telegram if `ZAD_REALTIME_PUSH_SECRET` is unset).
- **Multi-household:** an adult belongs to exactly one home. Two homes are linked (`zad_family_links`) with custody schedule and time-boxed delegation; a child without an account is just a name each home types. Custody does not drive notifications or escalation yet (stated in `AGENTS_CONTEXT.md`, `zad_custody_at` is internal).

## What would be needed for a "true shared household"
1. A household id on money, documents, maintenance, appointments and debts, with per-item privacy.
2. One household-level person registry instead of one per account.
3. Invite tokens bound to a person, admin approval, and a minor lock that survives leaving.
4. Resetting `family_id` on leave.

(Listed as observations only; nothing was changed.)

## Not verified
Runtime RLS behaviour, the full bodies of consent/view RPCs (`zad_view_relatives`, `zad_family_i_am_responsible`, glucose and custody RPCs), live flag values, data already in the database.
