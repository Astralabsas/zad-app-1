import { assertEquals } from "jsr:@std/assert@1";
import { isSecondTransaction, validPostedAt } from "./notificationHelpers.ts";

const T = Date.parse("2026-12-13T10:00:00Z");

Deno.test("isSecondTransaction: 2 min apart is a duplicate, 30 min apart is new, missing time is a duplicate", () => {
  assertEquals(isSecondTransaction(T, T + 2 * 60_000), false);
  assertEquals(isSecondTransaction(T, T + 30 * 60_000), true);
  assertEquals(isSecondTransaction(T + 30 * 60_000, T), true);
  assertEquals(isSecondTransaction(null, T), false);
  assertEquals(isSecondTransaction(T, null), false);
  assertEquals(isSecondTransaction(T, T + 10 * 60_000), false);
});

Deno.test("validPostedAt: number within now-30d..now+1d, else null", () => {
  assertEquals(validPostedAt(T - 1000, T), T - 1000);
  assertEquals(validPostedAt(T - 31 * 86_400_000, T), null);
  assertEquals(validPostedAt(T + 2 * 86_400_000, T), null);
  assertEquals(validPostedAt("123", T), null);
  assertEquals(validPostedAt(NaN, T), null);
  assertEquals(validPostedAt(undefined, T), null);
});
