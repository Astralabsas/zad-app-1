import { canSee } from "./visibilityMatrix.ts";
import { assertEquals } from "jsr:@std/assert@1";

const adultA = { id: "a", minor: false, guardian: true, familyId: "f" };
const adultB = { id: "b", minor: false, guardian: false, familyId: "f" };
const kid = { id: "k", minor: true, guardian: false, familyId: "f" };
const stranger = { id: "s", minor: false, guardian: false, familyId: "g" };

Deno.test("memory domain", () => {
  // a sees b true
  assertEquals(canSee(adultA, adultB, "memory"), true);
  // a sees kid false
  assertEquals(canSee(adultA, kid, "memory"), false);
  // kid sees a false
  assertEquals(canSee(kid, adultA, "memory"), false);
  // a sees stranger false
  assertEquals(canSee(adultA, stranger, "memory"), false);
  // a sees self true
  assertEquals(canSee(adultA, adultA, "memory"), true);
  // kid sees self false (minor self only tasks/goals)
  assertEquals(canSee(kid, kid, "memory"), false);
});

Deno.test("schedule domain", () => {
  // guardian a sees kid true
  assertEquals(canSee(adultA, kid, "schedule"), true);
  // b (not guardian) sees kid without consent false
  assertEquals(canSee(adultB, kid, "schedule"), false);
  // a sees b without consent false
  assertEquals(canSee(adultA, adultB, "schedule"), false);
  // a sees b with consent {schedule:true} true
  assertEquals(canSee(adultA, adultB, "schedule", { schedule: true }), true);
  // stranger with consent false
  assertEquals(canSee(stranger, adultA, "schedule", { schedule: true }), false);
});

Deno.test("every domain: kid viewer seeing a is false", () => {
  const domains = ["tasks", "goals", "spending", "budget_total", "medicines", "inventory", "memory", "schedule"] as const;
  for (const domain of domains) {
    assertEquals(canSee(kid, adultA, domain), false);
  }
});
