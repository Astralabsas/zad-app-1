import { assertEquals } from "jsr:@std/assert@1";
import { errandMetrics, type LogRow } from "./errandMetrics.ts";

Deno.test("full own flow", () => {
  const log: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "accepted", at: "2025-01-01T10:05:00Z" },
    { from: "accepted", to: "done", at: "2025-01-01T10:20:00Z" },
  ];
  const res = errandMetrics(log, 25.5);
  assertEquals(res, {
    outcome: "done",
    minutesToAnswer: 5,
    minutesToDone: 20,
    approvalWaitMinutes: null,
    usedAlternative: false,
    realSpend: 25.5,
  });
});

Deno.test("house flow with approval wait", () => {
  const log: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "accepted", at: "2025-01-01T10:02:00Z" },
    { from: "accepted", to: "awaiting_approval", at: "2025-01-01T10:10:00Z" },
    { from: "awaiting_approval", to: "accepted", at: "2025-01-01T10:25:30Z" },
    { from: "accepted", to: "done", at: "2025-01-01T10:40:00Z" },
  ];
  const res = errandMetrics(log, 50);
  assertEquals(res, {
    outcome: "done",
    minutesToAnswer: 2,
    minutesToDone: 40,
    approvalWaitMinutes: 15.5,
    usedAlternative: false,
    realSpend: 50,
  });
});

Deno.test("alternative flow", () => {
  const log: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "accepted", at: "2025-01-01T10:05:00Z" },
    { from: "accepted", to: "alt_accepted", at: "2025-01-01T10:15:00Z" },
    { from: "alt_accepted", to: "done", at: "2025-01-01T10:30:00Z" },
  ];
  const res = errandMetrics(log, 15);
  assertEquals(res, {
    outcome: "done",
    minutesToAnswer: 5,
    minutesToDone: 30,
    approvalWaitMinutes: null,
    usedAlternative: true,
    realSpend: 15,
  });
});

Deno.test("declined", () => {
  const log: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "declined", at: "2025-01-01T10:03:00Z" },
  ];
  const res = errandMetrics(log, 20);
  assertEquals(res, {
    outcome: "declined",
    minutesToAnswer: 3,
    minutesToDone: null,
    approvalWaitMinutes: null,
    usedAlternative: false,
    realSpend: null,
  });
});

Deno.test("expired", () => {
  const log: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "expired", at: "2025-01-01T11:00:00Z" },
  ];
  const res = errandMetrics(log, null);
  assertEquals(res, {
    outcome: "expired",
    minutesToAnswer: null,
    minutesToDone: null,
    approvalWaitMinutes: null,
    usedAlternative: false,
    realSpend: null,
  });
});

Deno.test("unsorted input", () => {
  const log: LogRow[] = [
    { from: "accepted", to: "done", at: "2025-01-01T10:20:00Z" },
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "accepted", at: "2025-01-01T10:05:00Z" },
  ];
  const res = errandMetrics(log, 10);
  assertEquals(res, {
    outcome: "done",
    minutesToAnswer: 5,
    minutesToDone: 20,
    approvalWaitMinutes: null,
    usedAlternative: false,
    realSpend: 10,
  });
});

Deno.test("empty", () => {
  const res = errandMetrics([], 10);
  assertEquals(res, {
    outcome: "open",
    minutesToAnswer: null,
    minutesToDone: null,
    approvalWaitMinutes: null,
    usedAlternative: false,
    realSpend: null,
  });
});

Deno.test("invalid date", () => {
  const log: LogRow[] = [
    { from: null, to: "open", at: "invalid-date" },
    { from: "open", to: "accepted", at: "2025-01-01T10:05:00Z" },
    { from: "accepted", to: "done", at: "2025-01-01T10:20:00Z" },
  ];
  const res = errandMetrics(log, 30);
  assertEquals(res, {
    outcome: "done",
    minutesToAnswer: null,
    minutesToDone: null,
    approvalWaitMinutes: null,
    usedAlternative: false,
    realSpend: 30,
  });
});

Deno.test("realSpend null when not done or amount 0/NaN", () => {
  const doneLog: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
    { from: "open", to: "done", at: "2025-01-01T10:10:00Z" },
  ];
  assertEquals(errandMetrics(doneLog, 0).realSpend, null);
  assertEquals(errandMetrics(doneLog, -10).realSpend, null);
  assertEquals(errandMetrics(doneLog, NaN).realSpend, null);
  assertEquals(errandMetrics(doneLog, null).realSpend, null);

  const openLog: LogRow[] = [
    { from: null, to: "open", at: "2025-01-01T10:00:00Z" },
  ];
  assertEquals(errandMetrics(openLog, 50).realSpend, null);
});
