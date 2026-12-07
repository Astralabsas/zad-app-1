import { assertEquals } from "jsr:@std/assert";
import { averageDailySpend, type SpendRow } from "./dailySpend.ts";

const NOW = new Date("2026-12-07T21:00:00Z");
const row = (daysAgo: number, amount: number, extra: Partial<SpendRow> = {}): SpendRow => ({
  amount, is_expense: true, txn_kind: "expense",
  created_at: new Date(NOW.getTime() - daysAgo * 86_400_000).toISOString(), ...extra,
});
const week = [0, 2, 4, 6, 9].map((d) => row(d, 100));

Deno.test("بيقسم على الأيام الفعلية مش ١٤", () => {
  assertEquals(averageDailySpend(week, NOW), 50);
});

Deno.test("الدخل والتحويل مش صرف", () => {
  const rows = [
    ...week,
    row(1, 20000, { txn_kind: "income", is_expense: false }),
    row(1, 900, { txn_kind: "transfer" }),
    row(1, 700, { txn_kind: null, is_expense: false }),
  ];
  assertEquals(averageDailySpend(rows, NOW), 50);
});

Deno.test("الأقدم من ٣٠ يوم برا الحساب", () => {
  assertEquals(averageDailySpend([...week, row(45, 9999)], NOW), 50);
});

Deno.test("داتا قليلة = مفيش رقم", () => {
  assertEquals(averageDailySpend(week.slice(0, 4), NOW), null);
  assertEquals(averageDailySpend([0, 0, 1, 1, 2].map((d) => row(d, 100)), NOW), null);
});
