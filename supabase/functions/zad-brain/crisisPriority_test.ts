import { assertEquals } from "jsr:@std/assert@1";
import { type Outflow, rescuePlan } from "./crisisPriority.ts";

const o = (name: string, amount: number, kind: Outflow["kind"], due?: string): Outflow => ({ name, amount, kind, due });

Deno.test("enough cash: musts paid, affordable luxury allowed, no crisis", () => {
  const p = rescuePlan(1000, [o("دوا", 100, "medicine"), o("قسط", 300, "installment"), o("مطعم", 200, "other")]);
  assertEquals(p.crisis, false);
  assertEquals(p.payNow.map((x) => x.name), ["دوا", "قسط"]);
  assertEquals(p.luxuryAffordable.map((x) => x.name), ["مطعم"]);
});
Deno.test("crisis: luxuries are deferred first, medicine is never the one left uncovered before others", () => {
  const p = rescuePlan(450, [o("مطعم", 150, "other"), o("قسط", 300, "installment"), o("دوا", 100, "medicine"), o("كهربا", 200, "bill")]);
  assertEquals(p.crisis, true);
  assertEquals(p.payNow.map((x) => x.name), ["دوا", "قسط"]);
  assertEquals(p.uncovered.map((x) => x.name), ["كهربا"]);
  assertEquals(p.defer.map((x) => x.name), ["مطعم"]);
  assertEquals(p.shortfall, 200);
});
Deno.test("nothing in the house is assumed: empty and junk inputs", () => {
  assertEquals(rescuePlan(0, []).crisis, false);
  assertEquals(rescuePlan(NaN, [o("x", -5, "bill"), o("y", NaN, "bill")]).payNow, []);
});
