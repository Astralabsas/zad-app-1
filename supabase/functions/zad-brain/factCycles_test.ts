import { assertEquals } from "jsr:@std/assert@1";
import { factCycleMap } from "./factCycles.ts";
import { restockKey, restockVerdict } from "../_shared/restockCycle.ts";

const NOW = Date.parse("2026-11-06T09:00:00Z");
const ago = (d: number) => new Date(NOW - d * 86_400_000).toISOString();
const fact = (over = {}) => ({ key: "restock_cycle:سكر", value: "بيجيب سكر تقريباً كل 10 يوم", confidence: 0.6, denied_at: null, expires_at: null, ...over });

Deno.test("active fact gives the cycle", () => {
  assertEquals(factCycleMap([fact()]).get("سكر"), 10);
});

Deno.test("denied, expired, low-confidence and unparsable facts are ignored", () => {
  assertEquals(factCycleMap([fact({ denied_at: "2026-11-01" })]).size, 0);
  assertEquals(factCycleMap([fact({ expires_at: "2026-11-01" })]).size, 0);
  assertEquals(factCycleMap([fact({ confidence: 0.4 })]).size, 0);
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
