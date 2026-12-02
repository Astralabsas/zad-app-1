import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { planRestock, urgency, type RestockItem } from "./pantryPriorities.ts";

Deno.test("budget covers everything", () => {
  const items: RestockItem[] = [
    { id: "rice", price: 20, tier: "essential", daysLeft: 3 },
    { id: "oil", price: 30, tier: "important", daysLeft: 2 },
    { id: "coffee", price: 10, tier: "luxury", daysLeft: 0 },
  ];

  const plan = planRestock(items, 60);

  assertEquals(plan.buy, ["rice", "oil", "coffee"]);
  assertEquals(plan.skip, []);
  assertEquals(plan.spent, 60);
  assertEquals(plan.essentialsShort, []);
});

Deno.test("essentials come before higher-value important items", () => {
  const plan = planRestock([
    { id: "essential", price: 50, tier: "essential", daysLeft: 5 },
    { id: "important", price: 50, tier: "important", daysLeft: 0 },
  ], 50);

  assertEquals(plan.buy, ["essential"]);
  assertEquals(plan.skip, ["important"]);
  assertEquals(plan.spent, 50);
  assertEquals(plan.essentialsShort, []);
});

Deno.test("the most urgent essential is bought when only one fits", () => {
  const plan = planRestock([
    { id: "later", price: 40, tier: "essential", daysLeft: 5 },
    { id: "sooner", price: 30, tier: "essential", daysLeft: 1 },
  ], 30);

  assertEquals(plan.buy, ["sooner"]);
  assertEquals(plan.skip, ["later"]);
  assertEquals(plan.spent, 30);
  assertEquals(plan.essentialsShort, ["later"]);
});

Deno.test("the remaining items use knapsack rather than greedy selection", () => {
  const plan = planRestock([
    { id: "a", price: 60, tier: "important", daysLeft: 0 },
    { id: "b", price: 50, tier: "important", daysLeft: 0 },
    { id: "c", price: 50, tier: "important", daysLeft: 0 },
  ], 100);

  assertEquals(plan.buy, ["b", "c"]);
  assertEquals(plan.skip, ["a"]);
  assertEquals(plan.spent, 100);
});

Deno.test("prices with piastres are bought exactly", () => {
  const plan = planRestock([
    { id: "first", price: 33.33, tier: "important", daysLeft: 2 },
    { id: "second", price: 66.67, tier: "luxury", daysLeft: 1 },
  ], 100);

  assertEquals(plan.buy, ["first", "second"]);
  assertEquals(plan.skip, []);
  assertEquals(plan.spent, 100);
});

Deno.test("a zero budget buys nothing and shortens every essential", () => {
  const plan = planRestock([
    { id: "essential", price: 10, tier: "essential", daysLeft: 0 },
    { id: "important", price: 20, tier: "important", daysLeft: 0 },
    { id: "luxury", price: 30, tier: "luxury", daysLeft: 0 },
  ], 0);

  assertEquals(plan.buy, []);
  assertEquals(plan.skip, ["essential", "important", "luxury"]);
  assertEquals(plan.spent, 0);
  assertEquals(plan.essentialsShort, ["essential"]);
});

Deno.test("spent never exceeds the budget", () => {
  const cases: Array<{ items: RestockItem[]; budget: number }> = [
    {
      budget: 60,
      items: [
        { id: "essential", price: 30, tier: "essential", daysLeft: 1 },
        { id: "important", price: 50, tier: "important", daysLeft: 0 },
        { id: "luxury", price: 40, tier: "luxury", daysLeft: 0 },
      ],
    },
    {
      budget: 50,
      items: [
        { id: "essential", price: 20, tier: "essential", daysLeft: 4 },
        { id: "important", price: 30, tier: "important", daysLeft: 2 },
      ],
    },
    {
      budget: 75,
      items: [
        { id: "essential", price: 25, tier: "essential", daysLeft: 2 },
        { id: "important", price: 30, tier: "important", daysLeft: 0 },
        { id: "luxury", price: 20, tier: "luxury", daysLeft: 0 },
      ],
    },
  ];

  for (const { items, budget } of cases) {
    const plan = planRestock(items, budget);
    assertEquals(plan.spent <= budget, true);
  }
});

Deno.test("urgency falls as days remaining increase", () => {
  assertEquals(urgency(0), 1);
  assertEquals(urgency(3), 0.25);
});

Deno.test("invalid prices days budgets and duplicate ids are rejected", () => {
  assertThrows(
    () => planRestock([{ id: "invalid", price: 0, tier: "essential", daysLeft: 0 }], 10),
    RangeError,
  );
  assertThrows(
    () => planRestock([{ id: "invalid", price: 10, tier: "essential", daysLeft: -1 }], 10),
    RangeError,
  );
  assertThrows(() => planRestock([], Number.NaN), RangeError);
  assertThrows(
    () => planRestock([
      { id: "duplicate", price: 10, tier: "essential", daysLeft: 0 },
      { id: "duplicate", price: 20, tier: "important", daysLeft: 0 },
    ], 30),
    RangeError,
  );
});

Deno.test("among essentials the one running out sooner wins, whatever the input order", () => {
  const plan = planRestock([
    { id: "later", price: 50, tier: "essential", daysLeft: 5 },
    { id: "sooner", price: 50, tier: "essential", daysLeft: 1 },
  ], 50);
  assertEquals(plan.buy, ["sooner"]);
  assertEquals(plan.essentialsShort, ["later"]);
});

Deno.test("equal value: the earlier item keeps the slot (deterministic)", () => {
  const plan = planRestock([
    { id: "first", price: 50, tier: "important", daysLeft: 0 },
    { id: "second", price: 50, tier: "important", daysLeft: 0 },
  ], 50);
  assertEquals(plan.buy, ["first"]);
});

Deno.test("money is rounded to the nearest piastre, never down: 0.29 does not fit in 0.28", () => {
  // 0.29 * 100 = 28.999999999999996 in floating point; flooring it would 'fit' a 0.28 budget.
  const plan = planRestock([{ id: "x", price: 0.29, tier: "essential", daysLeft: 0 }], 0.28);
  assertEquals(plan.buy, []);
  assertEquals(plan.essentialsShort, ["x"]);
});

Deno.test("disliked items are never suggested, even essentials, and are not reported short", () => {
  const plan = planRestock([
    { id: "bad-rice", price: 10, tier: "essential", daysLeft: 0, rating: "disliked" },
    { id: "bad-oil", price: 10, tier: "important", daysLeft: 0, rating: "disliked" },
    { id: "ok", price: 10, tier: "important", daysLeft: 5 },
  ], 1000);

  assertEquals(plan.buy, ["ok"]);
  assertEquals(plan.skip, ["bad-rice", "bad-oil"]);
  assertEquals(plan.spent, 10);
  assertEquals(plan.essentialsShort, []);
});

Deno.test("necessary outranks unrated, and impulse ranks below unrated", () => {
  const base = { price: 50, tier: "important" as const, daysLeft: 2 };
  // Budget fits one: necessary wins over a plain item with the same tier and urgency.
  assertEquals(
    planRestock([{ id: "plain", ...base }, { id: "need", ...base, rating: "necessary" }], 50).buy,
    ["need"],
  );
  // Impulse loses to a plain item even when the impulse one is more urgent.
  assertEquals(
    planRestock([
      { id: "whim", ...base, daysLeft: 0, rating: "impulse" },
      { id: "plain", ...base, daysLeft: 1 },
    ], 50).buy,
    ["plain"],
  );
  // The tier still dominates: a necessary luxury does not beat a plain important item.
  assertEquals(
    planRestock([
      { id: "plain", price: 50, tier: "important", daysLeft: 2 },
      { id: "need-lux", price: 50, tier: "luxury", daysLeft: 2, rating: "necessary" },
    ], 50).buy,
    ["plain"],
  );
});

Deno.test("null rating behaves as unrated", () => {
  const a = planRestock([{ id: "x", price: 5, tier: "luxury", daysLeft: 1, rating: null }], 5);
  assertEquals(a.buy, ["x"]);
});
