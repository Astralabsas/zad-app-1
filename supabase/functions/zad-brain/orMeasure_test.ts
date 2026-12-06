import { assertEquals } from "jsr:@std/assert@1";
import type { PlanCompare, RankCompare } from "./flagCompare.ts";
import { judgeHybrid, judgeLayered, percentile } from "./orMeasure.ts";

const plan = (o: Partial<PlanCompare> = {}): PlanCompare => ({
  fellBack: false, differs: false, essentials: [2, 2], items: [4, 4], spent: [10, 10], ms: [1, 5], ...o,
});
const rank = (o: Partial<RankCompare> = {}): RankCompare => ({ fellBack: false, orderDiffers: true, top3Same: 2, hitsDropped: 0, ...o });
const many = <T>(n: number, f: () => T) => Array.from({ length: n }, f);
const labels = { better: 60, worse: 2, same: 40 };

Deno.test("layered: too little data never passes", () => {
  const v = judgeLayered(many(10, plan), 3);
  assertEquals([v.passed, v.reason], [false, "not_enough_cases"]);
});

Deno.test("layered: enough clean data passes", () => {
  const v = judgeLayered(many(200, () => plan({ essentials: [2, 3] })), 20);
  assertEquals([v.passed, v.reason], [true, "ok"]);
});

Deno.test("layered: a single lost essential rejects", () => {
  const rows = [...many(199, plan), plan({ essentials: [2, 1] })];
  assertEquals(judgeLayered(rows, 20).reason, "essentials_regressed");
});

Deno.test("layered: fallback rate, dropped items and runtime each reject", () => {
  assertEquals(judgeLayered(many(200, (() => { let i = 0; return () => plan({ fellBack: i++ < 10 }); })()), 20).reason, "fallback_rate_high");
  assertEquals(judgeLayered(many(200, () => plan({ items: [10, 5] })), 20).reason, "items_dropped");
  assertEquals(judgeLayered(many(200, () => plan({ ms: [1, 900] })), 20).reason, "p95_runtime_high");
  assertEquals(judgeLayered([...many(199, plan), plan({ ms: [1, 3000] })], 20).reason, "max_runtime_high");
});

Deno.test("percentile", () => {
  assertEquals(percentile([], 0.95), 0);
  assertEquals(percentile([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 0.95), 10);
});

Deno.test("hybrid: passes only with enough data, labels and a clean number guard", () => {
  const rows = many(300, rank);
  assertEquals(judgeHybrid(rows, 20, 300, labels, 0).passed, true);
  assertEquals(judgeHybrid(rows, 20, 300, null, 0).reason, "needs_owner_labels");
  assertEquals(judgeHybrid(rows, 20, 300, labels, null).reason, "number_guard_not_measured");
  assertEquals(judgeHybrid(rows, 20, 300, labels, 1).reason, "number_guard_regressed");
  assertEquals(judgeHybrid(rows, 20, 100, labels, 0).reason, "embedding_coverage_low");
  assertEquals(judgeHybrid(rows, 5, 300, labels, 0).reason, "not_enough_households");
  assertEquals(judgeHybrid(many(5, rank), 20, 5, labels, 0).reason, "not_enough_queries");
  assertEquals(judgeHybrid(many(300, () => rank({ hitsDropped: 3 })), 20, 300, labels, 0).reason, "hits_dropped_high");
  assertEquals(judgeHybrid(rows, 20, 300, { better: 50, worse: 10, same: 40 }, 0).reason, "labels_worse_rate_high");
  assertEquals(judgeHybrid(rows, 20, 300, { better: 1, worse: 1, same: 98 }, 0).reason, "labels_not_better");
});

Deno.test("hybrid: empty input is safe", () => {
  assertEquals(judgeHybrid([], 0, 0, null, null).passed, false);
});
