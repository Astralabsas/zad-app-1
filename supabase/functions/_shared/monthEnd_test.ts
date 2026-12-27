import { assertEquals } from "jsr:@std/assert@1";
import { monthEndPlan, type MonthEndInput } from "./monthEnd.ts";

function run(input: MonthEndInput) {
  return monthEndPlan(input);
}

// 1. ok case
Deno.test("ok status", () => {
  const res = run({
    balance: 500,
    daysToPayday: 10,
    dueBeforePayday: [{ label: "rent", amount: 200 }],
    avgDailySpend: 20,
  });
  // free = 300, dailySafe = 30, avg 20 => ok
  assertEquals(res.status, "ok");
  assertEquals(res.free, 300);
  assertEquals(res.dailySafe, 30);
  assertEquals(res.cutPerDay, 0);
  assertEquals(res.shortBy, 0);
});

// 2. tight case with cutPerDay
Deno.test("tight status with cutPerDay", () => {
  const res = run({
    balance: 300,
    daysToPayday: 5,
    dueBeforePayday: [{ label: "phone", amount: 50 }],
    avgDailySpend: 60,
  });
  // free = 250, dailySafe = floor(250/5)=50, avg 60 => tight, cut 10
  assertEquals(res.status, "tight");
  assertEquals(res.free, 250);
  assertEquals(res.dailySafe, 50);
  assertEquals(res.cutPerDay, 10);
});

// 3. short case
Deno.test("short status", () => {
  const res = run({
    balance: 100,
    daysToPayday: 4,
    dueBeforePayday: [{ label: "loan", amount: 150 }],
    avgDailySpend: 30,
  });
  // free = -50, shortBy 50, dailySafe 0, cutPerDay = avgDailySpend - dailySafe = 30
  assertEquals(res.status, "short");
  assertEquals(res.free, -50);
  assertEquals(res.dailySafe, 0);
  assertEquals(res.shortBy, 50);
  assertEquals(res.cutPerDay, 30);
});

// 4. daysToPayday 0 treated as 1
Deno.test("daysToPayday zero", () => {
  const res = run({
    balance: 200,
    daysToPayday: 0,
    dueBeforePayday: [],
    avgDailySpend: 150,
  });
  // free = 200, dailySafe = floor(200/1)=200, ok
  assertEquals(res.dailySafe, 200);
  assertEquals(res.status, "ok");
});

// 5. ignore non‑positive or non‑finite due amounts
Deno.test("ignore invalid due amounts", () => {
  const res = run({
    balance: 400,
    daysToPayday: 4,
    dueBeforePayday: [
      { label: "a", amount: -10 },
      { label: "b", amount: 0 },
      { label: "c", amount: NaN },
      { label: "d", amount: 50 },
    ],
    avgDailySpend: 80,
  });
  // due sum = 50, free = 350, dailySafe = floor(350/4)=87.5
  assertEquals(res.free, 350);
  assertEquals(res.dailySafe, 87.5);
  assertEquals(res.status, "ok");
  assertEquals(res.cutPerDay, 0);
});

// 6. rounding floor for dailySafe
Deno.test("dailySafe floor rounding", () => {
  const res = run({
    balance: 100,
    daysToPayday: 3,
    dueBeforePayday: [],
    avgDailySpend: 30,
  });
  // free = 100, raw daily = 33.333..., floor2 => 33.33; >= avgSpend => ok
  assertEquals(res.dailySafe, 33.33);
  assertEquals(res.status, "ok");
  assertEquals(res.cutPerDay, 0);
});

// 7. NaN balance treated as 0
Deno.test("NaN balance treated as 0", () => {
  const res = run({
    balance: NaN,
    daysToPayday: 5,
    dueBeforePayday: [{ label: "x", amount: 20 }],
    avgDailySpend: 10,
  });
  // balance 0, due 20 => free = -20, short
  assertEquals(res.free, -20);
  assertEquals(res.status, "short");
  assertEquals(res.shortBy, 20);
});
