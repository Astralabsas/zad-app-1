import { assertEquals } from "jsr:@std/assert@1";
import { mayOffer } from "./offerCooldown.ts";

const DAY = 24 * 60 * 60 * 1000;
const NOW = Date.parse("2024-01-01T00:00:00Z");

Deno.test("empty state returns true", () => {
  assertEquals(mayOffer({}, NOW), true);
});

Deno.test("declines >= 2 returns false", () => {
  assertEquals(mayOffer({ declines: 2 }, NOW), false);
  assertEquals(mayOffer({ declines: 3 }, NOW), false);
});

Deno.test("declines < 2 does not block", () => {
  assertEquals(mayOffer({ declines: 1 }, NOW), true);
  assertEquals(mayOffer({ declines: 0 }, NOW), true);
});

Deno.test("declinedAt within 90 days returns false", () => {
  const declinedAt = new Date(NOW - 89 * DAY).toISOString();
  assertEquals(mayOffer({ declinedAt }, NOW), false);
});

Deno.test("declinedAt exactly 90 days returns true", () => {
  const declinedAt = new Date(NOW - 90 * DAY).toISOString();
  assertEquals(mayOffer({ declinedAt }, NOW), true);
});

Deno.test("declinedAt 1ms before 90 days returns false", () => {
  const declinedAt = new Date(NOW - (90 * DAY - 1)).toISOString();
  assertEquals(mayOffer({ declinedAt }, NOW), false);
});

Deno.test("offeredAt within 7 days returns false", () => {
  const offeredAt = new Date(NOW - 6 * DAY).toISOString();
  assertEquals(mayOffer({ offeredAt }, NOW), false);
});

Deno.test("offeredAt exactly 7 days returns true", () => {
  const offeredAt = new Date(NOW - 7 * DAY).toISOString();
  assertEquals(mayOffer({ offeredAt }, NOW), true);
});

Deno.test("offeredAt 1ms before 7 days returns false", () => {
  const offeredAt = new Date(NOW - (7 * DAY - 1)).toISOString();
  assertEquals(mayOffer({ offeredAt }, NOW), false);
});

Deno.test("unparsable dates are ignored", () => {
  assertEquals(mayOffer({ declinedAt: "invalid-date" }, NOW), true);
  assertEquals(mayOffer({ offeredAt: "invalid-date" }, NOW), true);
  assertEquals(mayOffer({ declinedAt: "invalid", offeredAt: "invalid" }, NOW), true);
});

Deno.test("null dates are ignored", () => {
  assertEquals(mayOffer({ declinedAt: null, offeredAt: null }, NOW), true);
});
