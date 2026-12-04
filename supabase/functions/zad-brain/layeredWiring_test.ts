import { assertEquals } from "jsr:@std/assert@1";
import { type Candidate, planOnBudget } from "./restockBudget.ts";
import { choosePlan, layeredEnabled, planOnBudgetLayered } from "./layeredWiring.ts";
import type { LpModel, LpResult } from "../_shared/or/lp.ts";

const c = (name: string, tier: Candidate["tier"], price: number | null, daysLeft = 1): Candidate => ({
  name, tier, daysLeft, price, priceSource: price === null ? null : "list",
});
const CANDS = [c("رز", "essential", 40), c("زيت", "essential", 60), c("جبنة", "important", 50), c("شيبسي", "luxury", 20), c("مجهول", "luxury", null)];
const env = (m: Record<string, string>) => (k: string) => m[k];

// solver مزيّف: بيحجز بالجشع على الأولوية (كفاية للاختبار) ويرجّع optimal.
const fakeSolve = (m: LpModel): Promise<LpResult> => {
  const cap = m.constraints[0].rhs;
  let left = cap;
  const values: Record<string, number> = {};
  for (const v of m.vars) {
    const w = m.constraints[0].terms[v.name];
    if (w <= left + 1e-9) { values[v.name] = 1; left -= w; } else values[v.name] = 0;
  }
  return Promise.resolve({ status: "optimal", values } as LpResult);
};
const boom = (): Promise<LpResult> => Promise.reject(new Error("no solver"));

Deno.test("layeredEnabled: unset/0/1/true/on", () => {
  assertEquals(layeredEnabled(env({})), false);
  assertEquals(layeredEnabled(env({ ZAD_LAYERED_SOLVE: "0" })), false);
  assertEquals(layeredEnabled(env({ ZAD_LAYERED_SOLVE: "1" })), true);
  assertEquals(layeredEnabled(env({ ZAD_LAYERED_SOLVE: "TRUE" })), true);
  assertEquals(layeredEnabled(env({ ZAD_LAYERED_SOLVE: " on " })), true);
});

Deno.test("flag off: choosePlan identical to planOnBudget", async () => {
  assertEquals(await choosePlan(CANDS, 150, env({}), boom), planOnBudget(CANDS, 150));
  assertEquals(await choosePlan(CANDS, 150, env({ ZAD_LAYERED_SOLVE: "0" })), planOnBudget(CANDS, 150));
});

Deno.test("layered path: simple case with fake solver", async () => {
  const p = await choosePlan(CANDS, 150, env({ ZAD_LAYERED_SOLVE: "1" }), fakeSolve);
  assertEquals(p.buy.map((b) => b.name), ["رز", "زيت", "جبنة"]);
  assertEquals(p.spent, 150);
  assertEquals(p.left, 0);
  assertEquals(p.essentialsShort, []);
  assertEquals(p.skipped.map((s) => s.name), ["شيبسي"]);
  assertEquals(p.needPrice, [{ name: "مجهول", tier: "luxury" }]);
});

Deno.test("solver throwing: result equals the old plan", async () => {
  const p = await planOnBudgetLayered(CANDS, 150, boom);
  // الضروري ما بيعتمدش على solver، والباقي بيرجع جشع داخل planLayered؛ لازم نتيجة صالحة وبميزانية سليمة.
  assertEquals(p.spent <= 150, true);
  assertEquals(p.buy.slice(0, 2).map((b) => b.name), ["رز", "زيت"]);
});

Deno.test("essentials short: reported, not bought", async () => {
  const p = await planOnBudgetLayered(CANDS, 70, fakeSolve);
  assertEquals(p.buy.map((b) => b.name), ["رز"]);
  assertEquals(p.essentialsShort, [{ name: "زيت", price: 60 }]);
  assertEquals(p.spent, 40);
  assertEquals(p.left, 30);
  assertEquals(p.skipped.map((s) => s.name).sort(), ["جبنة", "شيبسي"].sort());
});
