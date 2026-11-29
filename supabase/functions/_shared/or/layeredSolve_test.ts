import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import { type LayeredInput, type LayeredItem, type LayeredResult, layeredNumbers, planLayered, type SolveFn } from "./layeredSolve.ts";
import { checkNumbers } from "./numberGuard.ts";

const need = (id: string, amount: number, extra: Partial<LayeredItem> = {}): LayeredItem => ({ id, amount, layer: "need", ...extra });
const goal = (id: string, amount: number, extra: Partial<LayeredItem> = {}): LayeredItem => ({ id, amount, layer: "goal", ...extra });
const lux = (id: string, amount: number, extra: Partial<LayeredItem> = {}): LayeredItem => ({ id, amount, layer: "luxury", ...extra });

const line = (r: LayeredResult, id: string) => r.lines.find((l) => l.id === id)!;
const totalFunded = (r: LayeredResult) => r.lines.reduce((s, l) => s + l.fundedAmount, 0);

const failingSolver: SolveFn = () => Promise.reject(new Error("wasm down"));
const infeasibleSolver: SolveFn = () => Promise.resolve({ status: "infeasible", objective: null, values: {} });

Deno.test("all three layers funded in order, leftover computed", async () => {
  // need high 130 -> 270 left; goal 200 -> 70 left; luxury 50 -> 20 left.
  const r = await planLayered({
    available: 400,
    items: [need("n", 100, { high: 130 }), goal("g", 200, { priority: 10 }), lux("l", 50, { priority: 5 })],
  });
  assertEquals(line(r, "n").fundedAmount, 130);
  assertEquals(line(r, "g").fundedAmount, 200);
  assertEquals(line(r, "l").fundedAmount, 50);
  assertEquals(r.leftover, 20);
  assertEquals(r.needsShortfall, 0);
  assertEquals(r.paths, { need: "none", goal: "lp", luxury: "lp" });
  assertEquals(r.fallbackReason, undefined);
});

Deno.test("needs are held at high even when the mean would leave room for the luxury", async () => {
  // mean: 100 + 160 = 260 <= 300 would fund the luxury. high: 150 + 160 = 310 > 300 -> luxury unfunded.
  const r = await planLayered({
    available: 300,
    items: [need("n", 100, { high: 150 }), lux("l", 160, { priority: 3 })],
  });
  assertEquals(line(r, "n").fundedAmount, 150);
  assertEquals(line(r, "l").funded, false);
  assertEquals(line(r, "l").fundedAmount, 0);
  assertEquals(r.leftover, 150);
});

Deno.test("luxury is funded at the mean, not the high", async () => {
  const r = await planLayered({ available: 100, items: [lux("l", 60, { high: 120 })] });
  assertEquals(line(r, "l").fundedAmount, 60);
  assertEquals(r.leftover, 40);
});

Deno.test("high defaults to amount", async () => {
  const r = await planLayered({ available: 100, items: [need("n", 80)] });
  assertEquals(line(r, "n").fundedAmount, 80);
  assertEquals(r.leftover, 20);
});

Deno.test("goals never starve needs", async () => {
  const r = await planLayered({ available: 100, items: [need("n", 80), goal("g", 1000, { priority: 100 })] });
  assertEquals(line(r, "n").fundedAmount, 80);
  assertEquals(line(r, "n").funded, true);
  assertEquals(line(r, "g").fundedAmount, 20);
  assertEquals(line(r, "g").funded, false);
  assertEquals(r.leftover, 0);
});

Deno.test("luxury only gets what goals left", async () => {
  // goal takes all 100; luxury priority is huge but gets nothing.
  const r = await planLayered({ available: 100, items: [goal("g", 100, { priority: 1 }), lux("l", 10, { priority: 999 })] });
  assertEquals(line(r, "g").fundedAmount, 100);
  assertEquals(line(r, "l").fundedAmount, 0);
});

Deno.test("goals LP: weighted fractions by priority per money", async () => {
  // max 10a + 8b s.t. 100a + 50b <= 100 -> b = 1, a = 0.5.
  const r = await planLayered({ available: 100, items: [goal("a", 100, { priority: 10 }), goal("b", 50, { priority: 8 })] });
  assertEquals(r.paths.goal, "lp");
  assertEquals(line(r, "b").fundedAmount, 50);
  assertEquals(line(r, "a").fundedAmount, 50);
  assertEquals(line(r, "b").funded, true);
  assertEquals(line(r, "a").funded, false);
});

Deno.test("goal min: partial funding below min is withdrawn and passes to luxury", async () => {
  const r = await planLayered({ available: 50, items: [goal("g", 100, { min: 60 }), lux("l", 40, { priority: 1 })] });
  assertEquals(line(r, "g").fundedAmount, 0);
  assertEquals(line(r, "l").fundedAmount, 40);
  assertEquals(r.leftover, 10);
});

Deno.test("luxury MILP picks the best whole-item set (not the greedy one)", async () => {
  // 100 available: L2+L3 = 8 beats L1 = 5.
  const items = [lux("l1", 60, { priority: 5 }), lux("l2", 50, { priority: 4 }), lux("l3", 50, { priority: 4 })];
  const r = await planLayered({ available: 100, items });
  assertEquals(r.paths.luxury, "lp");
  assertEquals(line(r, "l1").fundedAmount, 0);
  assertEquals(line(r, "l2").fundedAmount, 50);
  assertEquals(line(r, "l3").fundedAmount, 50);
});

Deno.test("needs exceeding available: shortfall reported, no need dropped", async () => {
  const r = await planLayered({
    available: 100,
    items: [need("n1", 70, { priority: 5 }), need("n2", 50, { high: 60, priority: 1 }), goal("g", 10), lux("l", 10)],
  });
  assertEquals(r.needsFeasible, false);
  assertEquals(r.needsShortfall, 30);
  assertEquals(r.lines.filter((l) => l.layer === "need").map((l) => l.id), ["n1", "n2"]);
  assertEquals(line(r, "n1").fundedAmount, 70);
  assertEquals(line(r, "n1").funded, true);
  assertEquals(line(r, "n2").fundedAmount, 30);
  assertEquals(line(r, "n2").funded, false);
  assertEquals(line(r, "g").fundedAmount, 0);
  assertEquals(line(r, "l").fundedAmount, 0);
  assertEquals(r.leftover, 0);
});

Deno.test("zero available funds nothing and keeps every item listed", async () => {
  const r = await planLayered({ available: 0, items: [need("n", 5), goal("g", 5), lux("l", 5)] });
  assertEquals(r.lines.length, 3);
  assertEquals(totalFunded(r), 0);
  assertEquals(r.needsShortfall, 5);
  assertEquals(r.leftover, 0);
});

Deno.test("empty input and empty layers", async () => {
  const e = await planLayered({ available: 50, items: [] });
  assertEquals(e.lines, []);
  assertEquals(e.leftover, 50);
  assertEquals(e.paths, { need: "none", goal: "none", luxury: "none" });
  const onlyLux = await planLayered({ available: 50, items: [lux("l", 20)] });
  assertEquals(line(onlyLux, "l").fundedAmount, 20);
  assertEquals(onlyLux.leftover, 30);
});

Deno.test("deterministic tie-break by id (lp and greedy)", async () => {
  const items = [lux("b", 50, { priority: 1 }), lux("a", 50, { priority: 1 })];
  for (const solve of [undefined, failingSolver]) {
    const r = await planLayered({ available: 50, items }, solve);
    assertEquals(line(r, "a").fundedAmount, 50);
    assertEquals(line(r, "b").fundedAmount, 0);
    assertEquals(r.lines.map((l) => l.id), ["a", "b"]);
  }
});

Deno.test("solver throws: greedy path, valid result, reason solver_unavailable", async () => {
  // greedy by ratio: l1 (5/60) first, then l2/l3 do not fit in 40.
  const input: LayeredInput = {
    available: 200,
    items: [
      need("n", 20),
      goal("g1", 100, { priority: 10 }),
      goal("g2", 50, { priority: 8 }),
      lux("l1", 60, { priority: 5 }),
      lux("l2", 50, { priority: 4 }),
    ],
  };
  const r = await planLayered(input, failingSolver);
  assertEquals(r.paths, { need: "none", goal: "greedy", luxury: "greedy" });
  assertEquals(r.fallbackReason, "solver_unavailable");
  // 200 - 20 = 180: g2 (ratio .16) 50, g1 100 -> 30 left; l1 60 does not fit, l2 50 does not fit.
  assertEquals(line(r, "g2").fundedAmount, 50);
  assertEquals(line(r, "g1").fundedAmount, 100);
  assertEquals(line(r, "l1").fundedAmount, 0);
  assertEquals(r.leftover, 30);
  assert(totalFunded(r) <= 200);
});

Deno.test("solver infeasible status: greedy path, reason solver_infeasible", async () => {
  const r = await planLayered({ available: 100, items: [goal("g", 70, { priority: 1 })] }, infeasibleSolver);
  assertEquals(r.paths.goal, "greedy");
  assertEquals(r.fallbackReason, "solver_infeasible");
  assertEquals(line(r, "g").fundedAmount, 70);
});

Deno.test("solver returning an over-budget answer is rejected for greedy", async () => {
  const lying: SolveFn = () => Promise.resolve({ status: "optimal", objective: 1, values: { v0: 1 } });
  const r = await planLayered({ available: 100, items: [need("n", 90), goal("g", 50)] }, lying);
  assertEquals(r.paths.goal, "greedy");
  assertEquals(line(r, "g").fundedAmount, 10);
  assert(totalFunded(r) <= 100);
});

Deno.test("total funded never exceeds available (mixed case)", async () => {
  const items: LayeredItem[] = [
    need("n1", 33.33, { high: 41.67 }),
    goal("g1", 77.77, { priority: 3 }),
    goal("g2", 12.5, { priority: 2 }),
    lux("l1", 19.99, { priority: 1 }),
    lux("l2", 5.01, { priority: 1 }),
  ];
  for (const available of [0, 10, 41.67, 60, 100, 150, 1000]) {
    for (const solve of [undefined, failingSolver]) {
      const r = await planLayered({ available, items }, solve);
      assert(totalFunded(r) <= available + 1e-9, `available ${available}`);
      assertEquals(r.lines.length, items.length);
    }
  }
});

Deno.test("validation throws RangeError", async () => {
  const bad: LayeredInput[] = [
    { available: 10, items: [need("n", NaN)] },
    { available: 10, items: [goal("g", -1)] },
    { available: -1, items: [] },
    { available: NaN, items: [] },
    { available: 10, items: [need("n", 5, { high: 4 })] },
    { available: 10, items: [lux("l", 5, { min: -2 })] },
    { available: 10, items: [lux("l", 5, { priority: NaN })] },
    { available: 10, items: [lux("l", 5), lux("l", 6)] },
  ];
  for (const input of bad) await assertRejects(() => planLayered(input), RangeError);
});

Deno.test("layeredNumbers: checkNumbers accepts every quoted figure and rejects invented ones", async () => {
  const input: LayeredInput = {
    available: 400,
    items: [need("n", 100, { high: 130 }), goal("g", 200, { priority: 10 }), lux("l", 50, { priority: 5 })],
  };
  const r = await planLayered(input);
  const nums = layeredNumbers(input, r);
  assert(nums.includes(130) && nums.includes(200) && nums.includes(20) && nums.includes(380));
  const ok = checkNumbers("عندك 400 جنيه: الضروري 130 والهدف 200 والرفاهية 50 وفاضل 20 من 380 اتصرفوا", nums);
  assertEquals(ok, { ok: true, unknown: [] });
  const bad = checkNumbers("وفاضل 777 جنيه", nums);
  assertEquals(bad.ok, false);
  assertEquals(bad.unknown, [777]);
});
