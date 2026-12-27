import { assertEquals } from "jsr:@std/assert@1";
import { paydayHint, type Income } from "./payday.ts";

function iso(daysOffset: number, hour = 0): string {
  const d = new Date(Date.UTC(2023, 0, 15)); // 2023-01-15
  d.setUTCDate(d.getUTCDate() + daysOffset);
  d.setUTCHours(hour, 0, 0, 0);
  return d.toISOString();
}

const now = new Date(Date.UTC(2023, 0, 15, 12));

Deno.test("empty incomes -> null", () => {
  assertEquals(paydayHint([], null, null, now), null);
});

Deno.test("old income ignored", () => {
  const incomes: Income[] = [{ amount: 1000, created_at: iso(-30) }];
  assertEquals(paydayHint(incomes, null, null, now), null);
});

Deno.test("before anchor ignored", () => {
  const incomes: Income[] = [
    { amount: 500, created_at: iso(-25) },
    { amount: 600, created_at: iso(-26) },
    { amount: 1200, created_at: iso(-1) },
  ];
  const anchor = iso(-1); // anchor at/after candidate => excluded (strictly after anchor required)
  assertEquals(paydayHint(incomes, null, anchor, now), null);
});

Deno.test("near day with typical", () => {
  const now2 = new Date(Date.UTC(2023, 0, 4, 12));
  const incomes: Income[] = [
    { amount: 500, created_at: "2022-12-10T00:00:00.000Z" },
    { amount: 600, created_at: "2022-12-09T00:00:00.000Z" }, // typical median 550
    { amount: 400, created_at: "2023-01-03T00:00:00.000Z" }, // day 3, within last 3 days of now2 and near cycle day 2
  ];
  const hint = paydayHint(incomes, 2, null, now2);
  assertEquals(hint?.reason, "near_day");
});

Deno.test("far from day needs full typical", () => {
  const incomes: Income[] = [
    { amount: 500, created_at: iso(-25) },
    { amount: 600, created_at: iso(-26) }, // typical 550
    { amount: 560, created_at: iso(-1) }, // >= typical
  ];
  const hint = paydayHint(incomes, 2, null, now);
  assertEquals(hint?.reason, "big_income");
});

Deno.test("far from day insufficient typical -> null", () => {
  const incomes: Income[] = [
    { amount: 500, created_at: iso(-25) },
    { amount: 600, created_at: iso(-26) }, // typical 550
    { amount: 540, created_at: iso(-1) }, // < typical
  ];
  const hint = paydayHint(incomes, 2, null, now);
  assertEquals(hint, null);
});

Deno.test("no history uses largest in 35 days", () => {
  const incomes: Income[] = [
    { amount: 800, created_at: iso(-10) },
    { amount: 900, created_at: iso(-2) }, // largest recent
  ];
  const hint = paydayHint(incomes, null, null, now);
  assertEquals(hint?.amount, 900);
});

Deno.test("wrap month distance (day 30 vs cycle 1)", () => {
  const incomes: Income[] = [
    { amount: 500, created_at: iso(-20) },
    { amount: 600, created_at: iso(-21) }, // typical 550
    { amount: 560, created_at: "2023-02-01T10:00:00.000Z" }, // day 1, distance 1 from cycle 30
  ];
  const hint = paydayHint(incomes, 30, null, new Date("2023-02-02T12:00:00Z"));
  assertEquals(hint?.reason, "near_day");
});

Deno.test("latest wins when multiple candidates", () => {
  const incomes: Income[] = [
    { amount: 500, created_at: iso(-25) },
    { amount: 600, created_at: iso(-26) }, // typical 550
    { amount: 560, created_at: iso(-2) },
    { amount: 580, created_at: iso(-1) }, // later candidate
  ];
  const hint = paydayHint(incomes, null, null, now);
  assertEquals(hint?.amount, 580);
});
