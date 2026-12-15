import { assertEquals } from "jsr:@std/assert@1";
import { monthEndPlan } from "./monthEnd.ts";

Deno.test("ok case", () => {
  const input = {
    balance: 1000,
    daysToPayday: 10,
    dueBeforePayday: [{ label: "rent", amount: 500 }],
    avgDailySpend: 40,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, 500);
  assertEquals(result.dailySafe, 50);
  assertEquals(result.status, "ok");
  assertEquals(result.shortBy, 0);
  assertEquals(result.cutPerDay, 0);
});

Deno.test("tight case with cutPerDay", () => {
  const input = {
    balance: 100,
    daysToPayday: 10,
    dueBeforePayday: [],
    avgDailySpend: 20,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, 100);
  assertEquals(result.dailySafe, 10);
  assertEquals(result.status, "tight");
  assertEquals(result.shortBy, 0);
  assertEquals(result.cutPerDay, 10);
});

Deno.test("short case with shortBy", () => {
  const input = {
    balance: 100,
    daysToPayday: 10,
    dueBeforePayday: [{ label: "loan", amount: 150 }],
    avgDailySpend: 20,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, -50);
  assertEquals(result.dailySafe, 0);
  assertEquals(result.status, "short");
  assertEquals(result.shortBy, 50);
  assertEquals(result.cutPerDay, 20);
});

Deno.test("daysToPayday 0 treated as 1", () => {
  const input = {
    balance: 100,
    daysToPayday: 0,
    dueBeforePayday: [],
    avgDailySpend: 50,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, 100);
  assertEquals(result.dailySafe, 100);
  assertEquals(result.status, "ok");
});

Deno.test("negative/zero/NaN due amounts ignored", () => {
  const input = {
    balance: 100,
    daysToPayday: 10,
    dueBeforePayday: [
      { label: "neg", amount: -10 },
      { label: "zero", amount: 0 },
      { label: "nan", amount: NaN },
      { label: "valid", amount: 20 },
    ],
    avgDailySpend: 5,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, 80);
  assertEquals(result.dailySafe, 8);
  assertEquals(result.status, "ok");
});

Deno.test("rounding of dailySafe floors", () => {
  const input = {
    balance: 100,
    daysToPayday: 3,
    dueBeforePayday: [],
    avgDailySpend: 10,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, 100);
  assertEquals(result.dailySafe, 33.33);
  assertEquals(result.status, "tight");
  assertEquals(result.cutPerDay, 0); // 10 - 33.33 is negative, so 0
});

Deno.test("NaN balance treated as 0", () => {
  const input = {
    balance: NaN,
    daysToPayday: 10,
    dueBeforePayday: [{ label: "bill", amount: 50 }],
    avgDailySpend: 10,
  };
  const result = monthEndPlan(input);
  assertEquals(result.free, -50);
  assertEquals(result.dailySafe, 0);
  assertEquals(result.status, "short");
  assertEquals(result.shortBy, 50);
  assertEquals(result.cutPerDay, 10);
});
