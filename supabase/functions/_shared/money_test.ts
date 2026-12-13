import { assertEquals } from "jsr:@std/assert@1";
import { moneyDecimals, roundMoney } from "./money.ts";

Deno.test("moneyDecimals: fils currencies are 3, others 2, unknown 3", () => {
  for (const c of ["KWD", "bhd", "OMR", "JOD", "TND", "IQD", "LYD"]) assertEquals(moneyDecimals(c), 3, c);
  for (const c of ["EGP", "SAR", "AED", "USD"]) assertEquals(moneyDecimals(c), 2, c);
  assertEquals(moneyDecimals(null), 3);
  assertEquals(moneyDecimals(""), 3);
});

Deno.test("roundMoney: 350.125 KWD stays, 350.125 EGP rounds to 2", () => {
  assertEquals(roundMoney(350.125, "KWD"), 350.125);
  assertEquals(roundMoney(350.125, "EGP"), 350.13);
  assertEquals(roundMoney(12.5, "EGP"), 12.5);
  assertEquals(roundMoney(350.1254, undefined), 350.125);
});
