import { assertEquals } from "jsr:@std/assert@1";
import { type Income, paydayHint } from "./payday.ts";

Deno.test("empty incomes returns null", () => {
  const now = new Date("2025-05-10T12:00:00Z");
  const result = paydayHint([], 1, null, now);
  assertEquals(result, null);
});

Deno.test("old income ignored", () => {
  const now = new Date("2025-05-10T12:00:00Z");
  // 4 days old (outside 3-day window)
  const incomes: Income[] = [
    { amount: 5000, created_at: "2025-05-06T11:59:59Z" },
  ];
  const result = paydayHint(incomes, 6, null, now);
  assertEquals(result, null);
});

Deno.test("before anchor ignored", () => {
  const now = new Date("2025-05-10T12:00:00Z");
  const lastAnchorAt = "2025-05-09T10:00:00Z";
  // One income before anchor, one exactly at anchor time (needs to be strictly after)
  const incomes: Income[] = [
    { amount: 5000, created_at: "2025-05-08T10:00:00Z" },
    { amount: 5000, created_at: "2025-05-09T10:00:00Z" },
  ];
  const result = paydayHint(incomes, 8, lastAnchorAt, now);
  assertEquals(result, null);
});

Deno.test("near day with typical", () => {
  const now = new Date("2025-05-26T12:00:00Z");
  // Incomes older than 20 days to produce typical = 5000
  const incomes: Income[] = [
    { amount: 5000, created_at: "2025-04-01T10:00:00Z" },
    { amount: 5000, created_at: "2025-04-15T10:00:00Z" },
    // Candidate on day 25, cycleStartDay = 27 (diff = 2 <= 3), amount 3000 >= 0.6 * 5000
    { amount: 3000, created_at: "2025-05-25T10:00:00Z" },
  ];
  const result = paydayHint(incomes, 27, null, now);
  assertEquals(result, {
    amount: 3000,
    at: "2025-05-25T10:00:00Z",
    reason: "near_day",
  });
});

Deno.test("far from day needs full typical", () => {
  const now = new Date("2025-05-16T12:00:00Z");
  const history: Income[] = [
    { amount: 5000, created_at: "2025-04-01T10:00:00Z" },
    { amount: 5000, created_at: "2025-04-15T10:00:00Z" },
  ];

  // Cycle start is 1, candidate on day 15 (distance = 14 > 3).
  // 1) amount = 4000 (0.8 * typical, >= 0.6 but < 1.0) -> rejected
  const below = [
    ...history,
    { amount: 4000, created_at: "2025-05-15T10:00:00Z" },
  ];
  assertEquals(paydayHint(below, 1, null, now), null);

  // 2) amount = 5000 (>= 1.0 * typical) -> accepted with big_income
  const full = [
    ...history,
    { amount: 5000, created_at: "2025-05-15T10:00:00Z" },
  ];
  assertEquals(paydayHint(full, 1, null, now), {
    amount: 5000,
    at: "2025-05-15T10:00:00Z",
    reason: "big_income",
  });
});

Deno.test("no history uses largest", () => {
  const now = new Date("2025-05-10T12:00:00Z");
  // Only 1 income older than 20 days -> typical is null (< 2 incomes).
  // In last 35 days: past income 3000, candidate 4000 (largest).
  const incomes: Income[] = [
    { amount: 3000, created_at: "2025-04-30T12:00:00Z" },
    { amount: 4000, created_at: "2025-05-09T12:00:00Z" },
  ];
  assertEquals(paydayHint(incomes, null, null, now), {
    amount: 4000,
    at: "2025-05-09T12:00:00Z",
    reason: "big_income",
  });

  // Candidate is smaller than past income in last 35 days -> rejected
  const incomesSmaller: Income[] = [
    { amount: 5000, created_at: "2025-04-30T12:00:00Z" },
    { amount: 4000, created_at: "2025-05-09T12:00:00Z" },
  ];
  assertEquals(paydayHint(incomesSmaller, null, null, now), null);
});

Deno.test("wrap month distance (day 30 vs cycle 1)", () => {
  const now = new Date("2025-05-01T12:00:00Z");
  const history: Income[] = [
    { amount: 5000, created_at: "2025-03-01T10:00:00Z" },
    { amount: 5000, created_at: "2025-03-15T10:00:00Z" },
  ];
  // Candidate on day 30 (2025-04-30T12:00:00Z), cycleStartDay = 1.
  // Wrap distance: min(|30 - 1|, 31 - 29) = 2 <= 3 -> near_day
  const incomes: Income[] = [
    ...history,
    { amount: 3000, created_at: "2025-04-30T12:00:00Z" },
  ];
  const result = paydayHint(incomes, 1, null, now);
  assertEquals(result, {
    amount: 3000,
    at: "2025-04-30T12:00:00Z",
    reason: "near_day",
  });
});

Deno.test("latest wins", () => {
  const now = new Date("2025-05-10T12:00:00Z");
  const history: Income[] = [
    { amount: 5000, created_at: "2025-04-01T10:00:00Z" },
    { amount: 5000, created_at: "2025-04-15T10:00:00Z" },
  ];
  // Both candidates qualify within the last 3 days
  const incomes: Income[] = [
    ...history,
    { amount: 4000, created_at: "2025-05-08T10:00:00Z" },
    { amount: 4500, created_at: "2025-05-09T10:00:00Z" },
  ];
  const result = paydayHint(incomes, 9, null, now);
  assertEquals(result, {
    amount: 4500,
    at: "2025-05-09T10:00:00Z",
    reason: "near_day",
  });
});
