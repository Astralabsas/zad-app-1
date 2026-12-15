import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { mapPharmacy, travelKitEnabled, travelMessage } from "./travelKitWiring.ts";

Deno.test("travelKitEnabled: off by default", () => {
  assertEquals(travelKitEnabled(() => undefined), false);
  assertEquals(travelKitEnabled(() => "0"), false);
  assertEquals(travelKitEnabled(() => "on"), true);
});

Deno.test("mapPharmacy + travelMessage: shortage and clash", () => {
  const now = Date.parse("2026-12-15T00:00:00Z");
  const { meds, refills } = mapPharmacy([
    { name: "دواء أ", for_person: "الأب", daily_dose_count: 2, remaining_quantity: 6, units_per_dose: 1 },
    { name: "بلا جرعة", for_person: null, daily_dose_count: 0, remaining_quantity: 5, units_per_dose: 1 },
  ], now);
  assertEquals(meds.length, 1);
  assertEquals(refills[0].date.slice(0, 10), "2026-12-18");
  const msg = travelMessage("دبي", "2026-12-16", meds, refills);
  assertStringIncludes(msg, "دبي");
  assertStringIncludes(msg, "تجديد دواء الأب");
  assertStringIncludes(msg, "ينقص 12");
});
