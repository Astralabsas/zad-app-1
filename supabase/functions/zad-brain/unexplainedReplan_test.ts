import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  buildReplanPlan,
  detectUnexplainedDelta,
  extractBalanceSnapshotFromState,
  extractRecentlyAskedReplanTopics,
  replanActionMode,
  UNEXPLAINED_REPLAN_FLAG,
  unexplainedReplanCandidate,
  unexplainedReplanEnabled,
} from "./unexplainedReplan.ts";

const NOW = new Date("2026-12-18T12:00:00Z");

Deno.test("4.18 flag ZAD_UNEXPLAINED_REPLAN is OFF by default and only enables on === '1'", () => {
  assertEquals(UNEXPLAINED_REPLAN_FLAG, "ZAD_UNEXPLAINED_REPLAN");
  assertEquals(unexplainedReplanEnabled(() => undefined), false);
  assertEquals(unexplainedReplanEnabled(() => "0"), false);
  assertEquals(unexplainedReplanEnabled(() => "true"), false);
  assertEquals(unexplainedReplanEnabled((k) => k === UNEXPLAINED_REPLAN_FLAG ? "1" : undefined), true);

  // Flag-gated aware candidate returns null when OFF even with a real balance delta
  const off = unexplainedReplanCandidate({
    balance: { balanceBefore: 5000, balanceNow: 4200, txns: [], since: "2026-12-17T00:00:00Z" },
    now: NOW,
  }, () => undefined);
  assertEquals(off, null);
});

Deno.test("4.18 balance delta uses shared unexplainedGap and enforces boundedAct actionMode='ask'", () => {
  // Within tolerance -> null
  assertEquals(
    detectUnexplainedDelta({
      balance: { balanceBefore: 1000, balanceNow: 1004, txns: [], since: "2026-12-17T00:00:00Z" },
      now: NOW,
    }),
    null,
  );

  // Unexplained shortage (-350)
  const shortage = detectUnexplainedDelta({
    balance: {
      balanceBefore: 2000,
      balanceNow: 1450,
      txns: [{ amount: -200, at: "2026-12-17T10:00:00Z" }],
      since: "2026-12-17T00:00:00Z",
    },
    now: NOW,
  });
  assert(shortage !== null);
  assertEquals(shortage.trigger, "balance_delta");
  assertEquals(shortage.direction, "less");
  assertEquals(shortage.delta, -350);
  assertEquals(shortage.topicKey, "balance_drift:less");
  assertEquals(shortage.channelKey, "replan:balance_drift:less");
  assertEquals(shortage.question, "فيه ٣٥٠ ناقصة من الرصيد مش متسجلة، اتصرفت في إيه؟");
  assertEquals(shortage.actionMode, "ask");
  assertEquals(shortage.requiresConfirmation, true);

  // Unexplained surplus (+600)
  const surplus = detectUnexplainedDelta({
    balance: {
      balanceBefore: 1000,
      balanceNow: 1600,
      txns: [],
      since: "2026-12-17T00:00:00Z",
    },
    now: NOW,
  });
  assert(surplus !== null);
  assertEquals(surplus.direction, "more");
  assertEquals(surplus.delta, 600);
  assertEquals(surplus.question, "فيه ٦٠٠ زيادة في الرصيد مش متسجلة، جت منين؟");
});

Deno.test("4.18 detects withdrawal, bill, notification, and household_change triggers and emits ONE highest-priority Arabic question", () => {
  const withdrawal = detectUnexplainedDelta({
    events: [{ kind: "withdrawal", id: "atm1", label: "ATM البنك الأهلي", actualAmount: 500, occurredAt: "2026-12-18T08:00:00Z" }],
    now: NOW,
  });
  assert(withdrawal !== null);
  assertEquals(withdrawal.trigger, "withdrawal");
  assertEquals(withdrawal.direction, "less");
  assert(withdrawal.question.includes("سحب بـ٥٠٠"));

  const bill = detectUnexplainedDelta({
    events: [{ kind: "bill", id: "elec", label: "الكهرباء", expectedAmount: 300, actualAmount: 550, occurredAt: "2026-12-18T09:00:00Z" }],
    now: NOW,
  });
  assert(bill !== null);
  assertEquals(bill.trigger, "bill");
  assertEquals(bill.delta, -250);
  assert(bill.question.includes("فاتورة") && bill.question.includes("٢٥٠"));

  const notif = detectUnexplainedDelta({
    events: [{ kind: "notification", id: "sms1", label: "كارت 4532 1234 5678 9012", actualAmount: 700, direction: "less", occurredAt: "2026-12-18T10:00:00Z" }],
    now: NOW,
  });
  assert(notif !== null);
  assertEquals(notif.trigger, "notification");
  assert(!notif.question.includes("4532 1234 5678 9012")); // PII redacted
  assert(notif.question.includes("٧٠٠"));

  const household = detectUnexplainedDelta({
    events: [{ kind: "household_change", id: "guest", label: "ضيوف الأسبوع", expectedAmount: 400, actualAmount: 900, occurredAt: "2026-12-18T07:00:00Z" }],
    now: NOW,
  });
  assert(household !== null);
  assertEquals(household.trigger, "household_change");
  assert(household.question.includes("٥٠٠"));

  // Multiple simultaneous events still emit ONE single question (highest priority wins)
  const single = detectUnexplainedDelta({
    events: [
      { kind: "household_change", id: "h1", label: "ضيف", actualAmount: 200, occurredAt: "2026-12-18T07:00:00Z" },
      { kind: "notification", id: "n1", label: "خصم بنكي", actualAmount: 900, direction: "less", occurredAt: "2026-12-18T09:00:00Z" },
    ],
    now: NOW,
  });
  assertEquals(single?.trigger, "notification");
});

Deno.test("4.18 integrates with 4.23 ask-once semantics: 7-day dedupe across unsure:* and replan:* + memory resolution", () => {
  const input = {
    balance: { balanceBefore: 1000, balanceNow: 1500, txns: [], since: "2026-12-17T00:00:00Z" },
    now: NOW,
  };

  // Already asked by 4.23 (aware:unsure:balance_drift:more) within 7 days -> suppressed
  assertEquals(
    detectUnexplainedDelta({
      ...input,
      recentAsks: [{ channel: "aware:unsure:balance_drift:more", sent_at: "2026-12-15T10:00:00Z" }],
    }),
    null,
  );

  // Already asked by 4.18 (aware:replan:balance_drift:more) within 7 days -> suppressed
  assertEquals(
    detectUnexplainedDelta({
      ...input,
      recentAsks: [{ channel: "aware:replan:balance_drift:more", sent_at: "2026-12-16T10:00:00Z" }],
    }),
    null,
  );

  // Asked 9 days ago (> 7-day dedupe) -> allowed again
  assert(
    detectUnexplainedDelta({
      ...input,
      recentAsks: [{ channel: "aware:replan:balance_drift:more", sent_at: "2026-12-09T10:00:00Z" }],
    }) !== null,
  );

  // Already resolved in memory ([topic:balance_drift:more]) -> suppressed permanently
  assertEquals(
    detectUnexplainedDelta({
      ...input,
      memories: [{ scope: "unsure_resolved", note: "[topic:balance_drift:more] تحويل من حسابي التاني" }],
    }),
    null,
  );

  const topics = extractRecentlyAskedReplanTopics(
    [
      { channel: "aware:unsure:spending_spike:food", sent_at: "2026-12-16T00:00:00Z" },
      { channel: "aware:replan:withdrawal:atm1:2026-12-17", sent_at: "2026-12-17T00:00:00Z" },
    ],
    NOW.getTime(),
  );
  assert(topics.has("spending_spike:food"));
  assert(topics.has("withdrawal:atm1"));
});

Deno.test("4.18 buildReplanPlan produces structured replan payload + One Door write proposal without auto-executing", () => {
  const prompt = detectUnexplainedDelta({
    balance: { balanceBefore: 4000, balanceNow: 3400, txns: [], since: "2026-12-17T00:00:00Z" },
    now: NOW,
  })!;

  // Case 1: Expense logged + daily cap recalculated
  const expensePlan = buildReplanPlan({
    prompt,
    resolution: "log_expense",
    explanation: "صيانة الغسالة",
    category: "البيت",
    currency: "جنيه",
    currentRemainingBudget: 3000,
    daysLeftInCycle: 10,
    approved: false,
  });
  assertEquals(expensePlan.actionMode, "ask");
  assertEquals(expensePlan.requiresConfirmation, true);
  assertEquals(expensePlan.approved, false);
  assertEquals(expensePlan.shouldReplan, true);
  assertEquals(expensePlan.replanScope, "daily_cap");
  assertEquals(expensePlan.budgetImpact, {
    previousRemaining: 3000,
    projectedRemaining: 2400,
    daysLeftInCycle: 10,
    previousDailyCap: 300,
    adjustedDailyCap: 240,
  });
  assertEquals(expensePlan.proposedWrite, {
    tool: "log_transaction",
    oneDoorKind: "money.logged",
    input: {
      txn_kind: "expense",
      amount: 600,
      title: "صيانة الغسالة",
      category: "البيت",
      source_type: "replan",
    },
    summary: "مصروف: 600 جنيه — صيانة الغسالة (البيت)",
  });
  assert(expensePlan.memoryNote.startsWith("[topic:balance_drift:less]"));

  // Case 2: Transfer / old balance -> no write, no replan, tagged memory note prevents re-asking
  const transferPlan = buildReplanPlan({
    prompt,
    resolution: "transfer_or_old",
    currentRemainingBudget: 3000,
    daysLeftInCycle: 10,
    approved: true,
  });
  assertEquals(transferPlan.shouldReplan, false);
  assertEquals(transferPlan.replanScope, "none");
  assertEquals(transferPlan.proposedWrite, null);
  assertEquals(transferPlan.budgetImpact.projectedRemaining, 3000);
  assert(transferPlan.memoryNote.startsWith("[topic:balance_drift:less]"));

  // Case 3: Recurring change -> monthly_cycle replan scope
  const recurringPlan = buildReplanPlan({
    prompt,
    resolution: "recurring_change",
    explanation: "زيادة إيجار الجراج",
    currentRemainingBudget: 3000,
    daysLeftInCycle: 10,
    approved: true,
  });
  assertEquals(recurringPlan.replanScope, "monthly_cycle");
  assertEquals(recurringPlan.proposedWrite?.tool, "log_transaction");
  assertEquals(replanActionMode(600, 0.99), "ask");
});

Deno.test("4.18 extractBalanceSnapshotFromState parses budget state snapshots and skips transfers", () => {
  assertEquals(extractBalanceSnapshotFromState({}, []), null);
  const snap = extractBalanceSnapshotFromState(
    { balance_before: 5000, actual_balance: 4300, balance_anchored_at: "2026-12-15T00:00:00Z" },
    [
      { amount: 200, is_expense: true, created_at: "2026-12-16T10:00:00Z" },
      { amount: 1000, is_expense: true, created_at: "2026-12-16T11:00:00Z", transfer_to: "savings" },
    ],
  );
  assert(snap !== null);
  assertEquals(snap.txns.length, 1);
  assertEquals(snap.txns[0].amount, -200);
});
