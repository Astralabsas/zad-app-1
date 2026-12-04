import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { STAPLE_MIN_DAYS, stapleTraits } from "./staples.ts";

const DAY = 86_400_000;
const NOW = Date.parse("2026-12-01T12:00:00Z");
const ago = (d: number) => new Date(NOW - d * DAY).toISOString();
const obs = (name: string, ...days: number[]) => days.map((d) => ({ item_name: name, observed_at: ago(d) }));

Deno.test("a regular cycle with enough purchase days is a staple, with its evidence", () => {
  const [t, ...rest] = stapleTraits(obs("لبن", 29, 22, 15, 8, 1), [], NOW);
  assertEquals(rest, []);
  assertEquals(t, {
    trait: "staple",
    key: "لبن",
    value: { item: "لبن", cycle_days: 7, first_bought: ago(29).slice(0, 10), last_bought: ago(1).slice(0, 10), set_by_customer: false },
    evidence_count: 5,
    window_days: 240,
    confidence: 1,
  });
});

Deno.test("three days is the least evidence, and says so in its confidence", () => {
  assertEquals(STAPLE_MIN_DAYS, 3);
  assertEquals(stapleTraits(obs("رز", 40, 20, 1), [], NOW)[0].confidence, 0.5);
});

Deno.test("not enough evidence is no trait: two days, or one receipt read twice", () => {
  assertEquals(stapleTraits(obs("رز", 20, 1), [], NOW), []);
  assertEquals(stapleTraits(obs("رز", 20, 20, 20, 1), [], NOW), []);
});

Deno.test("irregular buying is not a cycle", () => {
  // gaps 2, 50, 3, 60
  assertEquals(stapleTraits(obs("شاي", 116, 114, 64, 61, 1), [], NOW), []);
});

Deno.test("bags and items bought only on occasions are not staples", () => {
  assertEquals(stapleTraits(obs("شنطة", 21, 14, 7), [], NOW), []);
  assertEquals(stapleTraits(obs("فحم", 21, 14, 7), [{ item_name: "فحم", restock_mode: "occasional" }], NOW), []);
});

Deno.test("the customer's own cycle beats the learned one", () => {
  const [t] = stapleTraits(obs("لبن", 15, 8, 1), [{ item_name: "لبن", restock_cycle_days: 3 }], NOW);
  assertEquals([t.value.cycle_days, t.value.set_by_customer], [3, true]);
});

Deno.test("the name shown is the latest spelling; future and broken dates are ignored", () => {
  const rows = [...obs("أرز", 21, 14), { item_name: "ارز", observed_at: ago(7) }, { item_name: "ارز", observed_at: ago(-3) }, { item_name: "ارز", observed_at: "x" }];
  const [t] = stapleTraits(rows, [], NOW);
  assertEquals([t.value.item, t.evidence_count], ["ارز", 3]);
});
