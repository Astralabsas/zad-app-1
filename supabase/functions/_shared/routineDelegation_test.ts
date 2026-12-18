import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  evaluateRoutineDelegation,
  executeRoutineDelegation,
  revokeRoutineRule,
  revokeRoutineRuleRpc,
  ROUTINE_DELEGATION_FLAG,
  routineDelegationEnabled,
  type RoutineRule,
} from "./routineDelegation.ts";

const envOf = (map: Record<string, string>) => (name: string) => map[name];

const ADULT_ACTOR = { userId: "adult-1", role: "admin", memberKind: "adult", isMinor: false };
const CHILD_ACTOR = { userId: "child-1", role: "child", memberKind: "child", isMinor: true };

const STAPLE_RULE: RoutineRule = {
  id: "rule-milk-weekly",
  userId: "adult-1",
  familyId: "fam-1",
  ruleKind: "recurring_staple",
  scope: "shopping",
  title: "حليب المراعي أسبوعي",
  scheduleCron: "0 8 * * 0",
  config: { item_name: "حليب المراعي", quantity: 2, unit: "لتر", store: "بنده" },
  requiresConfirm: true,
  enabled: true,
  revokedAt: null,
};

const BILL_RULE: RoutineRule = {
  id: "rule-elec-bill",
  userId: "adult-1",
  familyId: "fam-1",
  ruleKind: "bill_check",
  scope: "bills",
  title: "فاتورة الكهرباء",
  scheduleCron: "0 9 25 * *",
  config: { name: "فاتورة الكهرباء", amount: 420, due_day: 28 },
  requiresConfirm: true,
  enabled: true,
  revokedAt: null,
};

Deno.test("routineDelegation: ZAD_ROUTINE_DELEGATION flag is OFF by default", () => {
  assertEquals(routineDelegationEnabled(envOf({})), false);
  assertEquals(routineDelegationEnabled(envOf({ [ROUTINE_DELEGATION_FLAG]: "0" })), false);
  assertEquals(routineDelegationEnabled(envOf({ [ROUTINE_DELEGATION_FLAG]: "1" })), true);
  assertEquals(routineDelegationEnabled(envOf({ [ROUTINE_DELEGATION_FLAG]: "true" })), true);

  const blocked = evaluateRoutineDelegation({
    rule: { ...STAPLE_RULE, requiresConfirm: false },
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    env: envOf({}),
  });
  assertEquals(blocked.decision, "blocked");
  assertEquals(blocked.reason, "flag_disabled");
});

Deno.test("routineDelegation: strictly enforces enabled=true and revokedAt===null (instant revoke blocks immediately)", () => {
  const env = envOf({ [ROUTINE_DELEGATION_FLAG]: "1" });

  // Disabled rule -> blocked
  const disabled = evaluateRoutineDelegation({
    rule: { ...STAPLE_RULE, enabled: false, requiresConfirm: false },
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    env,
  });
  assertEquals(disabled.decision, "blocked");
  assertEquals(disabled.reason, "rule_disabled");

  // Revoked rule -> blocked even if caller mistakenly passes enabled=true
  const revoked = revokeRoutineRule(STAPLE_RULE, "2026-12-18T12:00:00Z");
  assertEquals(revoked.enabled, false);
  assertEquals(revoked.revokedAt, "2026-12-18T12:00:00Z");

  const afterRevoke = evaluateRoutineDelegation({
    rule: { ...revoked, enabled: true },
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    confirmation: { confirmed: true },
    env,
  });
  assertEquals(afterRevoke.decision, "blocked");
  assertEquals(afterRevoke.reason, "rule_revoked");
});

Deno.test("routineDelegation: blocks children/minors on money/bills/health/pharmacy scopes", () => {
  const env = envOf({ [ROUTINE_DELEGATION_FLAG]: "1" });

  for (const scope of ["money", "bills", "health", "pharmacy"] as const) {
    const res = evaluateRoutineDelegation({
      rule: { ...BILL_RULE, scope, requiresConfirm: false },
      actor: CHILD_ACTOR,
      windowKey: "2026-12",
      confirmation: { confirmed: true },
      env,
    });
    assertEquals(res.decision, "blocked");
    assertEquals(res.reason, "minor_restricted_scope");
  }

  // Non-restricted scope (reminders/shopping) allowed for child with confirmation
  const allowed = evaluateRoutineDelegation({
    rule: { ...STAPLE_RULE, userId: "child-1", requiresConfirm: true },
    actor: CHILD_ACTOR,
    windowKey: "2026-W51",
    confirmation: { confirmed: true },
    env,
  });
  assertEquals(allowed.decision, "ready_to_commit");
});

Deno.test("routineDelegation: NEVER bypasses confirmation when requiresConfirm is true and maps to One Door zad_commit_intent", () => {
  const env = envOf({ [ROUTINE_DELEGATION_FLAG]: "1" });

  // Unconfirmed with requiresConfirm=true -> needs_confirmation (NEVER ready_to_commit)
  const pending = evaluateRoutineDelegation({
    rule: STAPLE_RULE,
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    env,
  });
  assertEquals(pending.decision, "needs_confirmation");
  assertEquals(pending.reason, "confirmation_required");
  assertStringIncludes(pending.confirmPromptAr ?? "", "حليب المراعي");
  assertEquals(pending.commitIntent?.kind, "shopping.added");
  assertEquals(pending.commitIntent?.client_event_id, "routine:rule-milk-weekly:2026-W51");

  // Confirmed -> ready_to_commit with manual source
  const confirmed = evaluateRoutineDelegation({
    rule: STAPLE_RULE,
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    confirmation: { confirmed: true, confirmedBy: "adult-1" },
    env,
  });
  assertEquals(confirmed.decision, "ready_to_commit");
  assertEquals(confirmed.commitIntent?.kind, "shopping.added");
  assertEquals(confirmed.commitIntent?.source, "manual");
  assertEquals(confirmed.commitIntent?.payload.item_name, "حليب المراعي");
  assertEquals(confirmed.commitIntent?.payload.quantity, 2);

  // Bill check -> obligation.added
  const billConfirmed = evaluateRoutineDelegation({
    rule: BILL_RULE,
    actor: ADULT_ACTOR,
    windowKey: "2026-12",
    confirmation: { confirmed: true },
    env,
  });
  assertEquals(billConfirmed.decision, "ready_to_commit");
  assertEquals(billConfirmed.commitIntent?.kind, "obligation.added");
  assertEquals(billConfirmed.commitIntent?.payload.amount, 420);

  // Scheduled reminder -> appointment.added
  const reminder = evaluateRoutineDelegation({
    rule: {
      id: "rule-rem-1",
      userId: "adult-1",
      ruleKind: "scheduled_reminder",
      scope: "reminders",
      title: "موعد تنظيف الفلتر",
      config: { starts_at: "2026-12-20T09:00:00Z", recurrence: "monthly" },
      requiresConfirm: false,
      enabled: true,
      revokedAt: null,
    },
    actor: ADULT_ACTOR,
    windowKey: "2026-12-20",
    env,
  });
  assertEquals(reminder.decision, "ready_to_commit");
  assertEquals(reminder.commitIntent?.kind, "appointment.added");
  assertEquals(reminder.commitIntent?.source, "cron");
});

Deno.test("routineDelegation: executeRoutineDelegation commits ONLY via zad_commit_intent RPC and revokeRoutineRuleRpc calls revoke RPC", async () => {
  const env = envOf({ [ROUTINE_DELEGATION_FLAG]: "1" });
  const rpcCalls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const mockSb = {
    rpc: (fn: string, args: Record<string, unknown>) => {
      rpcCalls.push({ fn, args });
      if (fn === "zad_commit_intent") {
        return Promise.resolve({ data: { ok: true, duplicate: false, row_id: "row-99" }, error: null });
      }
      if (fn === "zad_revoke_routine_delegation") {
        return Promise.resolve({ data: { ok: true, revoked_at: "2026-12-18T13:00:00Z" }, error: null });
      }
      return Promise.resolve({ data: null, error: { message: "unknown_rpc" } });
    },
  };

  // Unconfirmed rule with requiresConfirm=true MUST NOT invoke zad_commit_intent
  const notCommitted = await executeRoutineDelegation(mockSb, {
    rule: STAPLE_RULE,
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    env,
  });
  assertEquals(notCommitted.committed, false);
  assertEquals(notCommitted.evaluation.decision, "needs_confirmation");
  assertEquals(rpcCalls.length, 0);

  // Confirmed rule commits through One Door `zad_commit_intent`
  const committed = await executeRoutineDelegation(mockSb, {
    rule: STAPLE_RULE,
    actor: ADULT_ACTOR,
    windowKey: "2026-W51",
    confirmation: { confirmed: true },
    env,
  });
  assertEquals(committed.committed, true);
  assertEquals(committed.rowId, "row-99");
  assertEquals(rpcCalls.length, 1);
  assertEquals(rpcCalls[0].fn, "zad_commit_intent");

  // Instant revoke RPC
  const rev = await revokeRoutineRuleRpc(mockSb, STAPLE_RULE.id);
  assertEquals(rev.ok, true);
  assertEquals(rev.revokedAt, "2026-12-18T13:00:00Z");
  assertEquals(rpcCalls[1].fn, "zad_revoke_routine_delegation");
});
