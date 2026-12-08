import { assertEquals } from "jsr:@std/assert@1";
import { amazonDays, computeNeeds } from "./amazonNeeds.ts";

const row = (item_name: string, days_left: number | string | null, confidence = "prior") =>
  ({ item_id: item_name, item_name, days_left, confidence });

Deno.test("computeNeeds: «هيخلص» comes from the app's days, and a failed read invents none", () => {
  const inv = [
    { item_name: "عيش", quantity: 10, low_stock_threshold: 2 },
    { item_name: "شاي", quantity: 5, low_stock_threshold: 2 },
  ];
  const needs = computeNeeds(inv, [], 10, amazonDays([row("عيش", "1.5"), row("شاي", 18.8)]));
  assertEquals(needs.map((n) => [n.name, n.score]), [["عيش", 4]]);
  assertEquals(needs[0].reason.includes("أفراد البيت"), true);
  assertEquals(computeNeeds(inv, [], 10, amazonDays(null)).length, 0);
});

Deno.test("amazonDays: «لسه» holds a prior item out, a learned one stays, junk is dropped", () => {
  const m = amazonDays(
    [row("عيش", 0), row("لبن", null), row("رز", 2), row("سكر", 4, "known"), row("سكر", 1, "known")],
    [{ item_name: "عيش", held: true }, { item_name: "سكر", held: true }, null],
  );
  assertEquals([...m.entries()].map(([k, v]) => [k, v.daysLeft]), [["رز", 2], ["سكر", 1]]);
});
