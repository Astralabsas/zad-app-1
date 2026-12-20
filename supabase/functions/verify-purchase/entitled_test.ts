import { assertEquals } from "jsr:@std/assert@1";
import { isPaidPeriod } from "./entitled.ts";

const now = 1_000_000;

Deno.test("a paid period counts even after auto-renewal was turned off", () => {
  const cancelled = { expiryTimeMillis: "2000000", cancelReason: 0 };
  assertEquals(isPaidPeriod(cancelled, now), true);
  assertEquals(isPaidPeriod({ expiryTimeMillis: "2000000", paymentState: 1 }, now), true);
});

Deno.test("expired, unpaid or unreadable is not entitled", () => {
  assertEquals(isPaidPeriod({ expiryTimeMillis: "1000000", paymentState: 1 }, now), false);
  assertEquals(isPaidPeriod({ expiryTimeMillis: "2000000", paymentState: 0 }, now), false);
  assertEquals(isPaidPeriod({ expiryTimeMillis: "soon" }, now), false);
});
