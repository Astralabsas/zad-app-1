import { assertEquals } from "jsr:@std/assert@1";
import { measureRecurringBills } from "./recurringBillsMeasure.ts";
import type { BankTxn } from "./recurringBills.ts";

const NOW = new Date("2026-11-28T10:00:00Z");
const tx = (m: string, a: number, d: string): BankTxn =>
  ({ id: `${m}-${d}`, merchant_name: m, amount: a, created_at: `${d}T09:00:00Z`, txn_kind: "expense" });
const monthly = (m: string, a: number) => ["2026-09-05", "2026-10-05", "2026-11-05"].map((d) => tx(m, a, d));

Deno.test("measure: matched candidate, unconfirmed candidate, missed truth", () => {
  const r = measureRecurringBills([
    { txns: [...monthly("عيادة", 500), ...monthly("نادي", 300)], confirmed: ["عيادة"] },
    // التزام مؤكد بمبلغ بيتغير = الكاشف مايلقطوش (تفويت)
    { txns: ["2026-09-03", "2026-10-03", "2026-11-03"].map((d, i) => tx("كهربا", [100, 400, 90][i], d)), confirmed: ["كهربا"] },
  ], NOW);
  assertEquals([r.users, r.candidates, r.matched, r.unconfirmed, r.truth, r.found], [2, 2, 1, 1, 2, 1]);
  assertEquals(r.precision, 0.5);
  assertEquals(r.recall, 0.5);
});

Deno.test("measure: empty input = null ratios, no throw", () => {
  const r = measureRecurringBills([], NOW);
  assertEquals([r.candidates, r.truth, r.precision, r.recall], [0, 0, null, null]);
});
