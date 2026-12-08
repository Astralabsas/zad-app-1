import { assertEquals } from "jsr:@std/assert@1";
import { rangeAgrees, runoutById, runoutDaysByName, runoutOf } from "./pantryRunout.ts";

const row = (item_id: string, item_name: string, days_left: number | string | null, confidence: string | null = "known") =>
  ({ item_id, item_name, days_left, confidence });

Deno.test("no number is no number, never zero", () => {
  assertEquals(runoutOf(row("1", "رز", null, null)), null);
  assertEquals(runoutOf(undefined), null);
  assertEquals(runoutById(null).size, 0);
  assertEquals(runoutDaysByName({ message: "down" }).size, 0);
});

Deno.test("rows map by id, and by name with the nearest run-out", () => {
  const rows = [row("1", "رز", "5.0"), row("2", "رز", 2, "prior"), row("3", "شاي", null, null)];
  assertEquals(runoutById(rows).get("1"), { daysLeft: 5, confidence: "known" });
  assertEquals(runoutById(rows).has("3"), false);
  assertEquals(runoutDaysByName(rows).get("رز"), 2);
});

Deno.test("a range that does not contain the number is not shown beside it", () => {
  assertEquals(rangeAgrees(3, 2, 5), true);
  assertEquals(rangeAgrees(3, 4, 9), false);
  assertEquals(rangeAgrees(30, 4, 9), false);
  assertEquals(rangeAgrees(30, 4, null), true);
  assertEquals(rangeAgrees(null, 4, 9), true);
});
