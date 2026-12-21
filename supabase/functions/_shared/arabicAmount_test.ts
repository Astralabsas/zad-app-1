import { assertEquals } from "jsr:@std/assert@1";
import { parseAmountEgp } from "./arabicAmount.ts";

Deno.test("parseAmountEgp - basic integer", () => {
  assertEquals(parseAmountEgp("اشتري بـ ٢٠٠ جنيه"), 200);
});

Deno.test("parseAmountEgp - thousands comma", () => {
  assertEquals(parseAmountEgp("1,250 جنيه"), 1250);
});

Deno.test("parseAmountEgp - alf multiplier", () => {
  assertEquals(parseAmountEgp("٣ آلاف"), 3000);
});

Deno.test("parseAmountEgp - alf and half", () => {
  assertEquals(parseAmountEgp("2 ألف ونص"), 2500);
});

Deno.test("parseAmountEgp - number and half", () => {
  assertEquals(parseAmountEgp("15 ونص"), 15.5);
});

Deno.test("parseAmountEgp - decimal with arabic dot", () => {
  assertEquals(parseAmountEgp("ب ١٢٫٥"), 12.5);
});

Deno.test("parseAmountEgp - standalone alf", () => {
  assertEquals(parseAmountEgp("الف جنيه"), 1000);
});

Deno.test("parseAmountEgp - standalone miya", () => {
  assertEquals(parseAmountEgp("مية جنيه"), 100);
});

Deno.test("parseAmountEgp - no number", () => {
  assertEquals(parseAmountEgp("مفيش"), null);
});

Deno.test("parseAmountEgp - ruba", () => {
  assertEquals(parseAmountEgp("ربع"), null);
});
