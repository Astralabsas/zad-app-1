import { assertEquals } from "jsr:@std/assert@1";
import { factCycleMap } from "./factCycles.ts";
import { restockKey, restockVerdict } from "../_shared/restockCycle.ts";

const NOW = Date.parse("2026-11-06T09:00:00Z");
const ago = (d: number) => new Date(NOW - d * 86_400_000).toISOString();
const fact = (over = {}) => ({ key: "restock_cycle:سكر", value: "بيجيب سكر تقريباً كل 10 يوم", confidence: 0.6, source: "said", denied_at: null, expires_at: null, ...over });

Deno.test("active fact gives the cycle", () => {
  assertEquals(factCycleMap([fact()]).get("سكر"), 10);
});

Deno.test("denied, expired, low-confidence and unparsable facts are ignored", () => {
  assertEquals(factCycleMap([fact({ denied_at: "2026-11-01" })]).size, 0);
  assertEquals(factCycleMap([fact({ expires_at: "2026-11-01" })]).size, 0);
  assertEquals(factCycleMap([fact({ confidence: 0.4 })]).size, 1); // مؤكدة (said): الثقة مابتفرقش
  assertEquals(factCycleMap([fact({ value: "بيحب السكر" })]).size, 0);
  assertEquals(factCycleMap([fact({ key: "likes:سكر" })]).size, 0);
});

Deno.test("fact cycle changes the expected consumption: bought 12 days ago, sugar default 30 vs fact 10", () => {
  const base = { name: "سكر", quantity: 1, threshold: 1, purchaseDays: [ago(12)] };
  assertEquals(restockVerdict(base, NOW).due, false);
  const v = restockVerdict({ ...base, factCycleDays: factCycleMap([fact()]).get(restockKey("سكر")) }, NOW);
  assertEquals(v.cycleDays, 10);
  assertEquals(v.due, true);
});

Deno.test("manual cycleOverride beats the fact", () => {
  const v = restockVerdict({ name: "سكر", quantity: 1, purchaseDays: [ago(12)], cycleOverride: 40, factCycleDays: 10 }, NOW);
  assertEquals(v.cycleDays, 40);
  assertEquals(v.due, false);
});

Deno.test("denied fact leaves the verdict unchanged", () => {
  const base = { name: "سكر", quantity: 1, threshold: 1, purchaseDays: [ago(12)] };
  const m = factCycleMap([fact({ denied_at: "2026-11-01" })]);
  assertEquals(restockVerdict({ ...base, factCycleDays: m.get("سكر") ?? null }, NOW), restockVerdict(base, NOW));
});

// ── P3.5: المؤكدة بس + الفلاج ──
const said = (over = {}) => fact(over);

Deno.test("P3.5: inferred (unconfirmed) fact is not a shortage input, said is", () => {
  assertEquals(factCycleMap([fact({ source: "inferred" })]).size, 0);
  assertEquals(factCycleMap([fact({ source: undefined })]).size, 0); // من غير source
  assertEquals(factCycleMap([said()]).get("سكر"), 10);
  // «آه» بتحوّل المستنتجة لـsaid: مدخل. «لأ» بتحط denied_at: مش مدخل.
  assertEquals(factCycleMap([said({ denied_at: "2026-11-01" })]).size, 0);
});

Deno.test("P3.5: locked flag = empty map = verdict identical to the old behavior", () => {
  const rows = [said(), fact({ key: "restock_cycle:لبن", source: "inferred" })];
  assertEquals(factCycleMap(rows, false).size, 0);
  for (const bought of [3, 12, 40]) {
    const base = { name: "سكر", quantity: 1, threshold: 1, purchaseDays: [ago(bought)] };
    const locked = factCycleMap(rows, false).get(restockKey("سكر")) ?? null;
    assertEquals(restockVerdict({ ...base, factCycleDays: locked }, NOW), restockVerdict(base, NOW));
  }
});

Deno.test("P3.5: flag on changes the verdict (fails without the wiring)", () => {
  const base = { name: "سكر", quantity: 1, threshold: 1, purchaseDays: [ago(12)] };
  const on = factCycleMap([said()], true).get(restockKey("سكر")) ?? null;
  assertEquals(restockVerdict(base, NOW).due, false);
  assertEquals(restockVerdict({ ...base, factCycleDays: on }, NOW).due, true);
});

Deno.test("numbers guard: every cycle day is a number written in its confirmed fact value", () => {
  const rows = [said({ value: "بيجيب سكر تقريباً كل 10 يوم" }), said({ key: "restock_cycle:رز", value: "بيجيب رز تقريباً كل 21 يوم" })];
  const m = factCycleMap(rows);
  for (const r of rows) {
    const days = m.get(r.key.slice("restock_cycle:".length))!;
    assertEquals(r.value.includes(String(days)), true);
  }
  assertEquals(m.size, 2);
});
