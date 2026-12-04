import { assertEquals } from "jsr:@std/assert@1";
import { coldStartPlan } from "./coldStart.ts";

Deno.test("cold start: only income and payday are asked, never a third", () => {
  const p = coldStartPlan({ missing: ["gender", "pay_day", "income_source", "preferred_name"], notificationsSeen: 0, asked: [] });
  assertEquals(p.ask, ["income_source", "pay_day"]);
  assertEquals(p.silentLearning, true);
});
Deno.test("cold start: a question already asked uses up the budget", () => {
  assertEquals(coldStartPlan({ missing: ["income_source", "pay_day"], notificationsSeen: 1, asked: ["x"] }).ask, ["income_source"]);
  assertEquals(coldStartPlan({ missing: ["income_source", "pay_day"], notificationsSeen: 1, asked: ["x", "y"] }).ask, []);
});
Deno.test("cold start: ends once essentials known and two notifications seen; unknown stays unasked", () => {
  const p = coldStartPlan({ missing: ["gender"], notificationsSeen: 2, asked: [] });
  assertEquals(p, { active: false, ask: [], silentLearning: false });
});
Deno.test("cold start: silent learning stops after two notifications even with missing essentials", () => {
  const p = coldStartPlan({ missing: ["pay_day"], notificationsSeen: 3, asked: [] });
  assertEquals(p.silentLearning, false);
  assertEquals(p.ask, ["pay_day"]);
});
