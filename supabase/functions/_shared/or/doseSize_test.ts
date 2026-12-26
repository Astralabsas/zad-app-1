// الجرعة كام وحدة مش معروفة = التذكير في معاده بنفس العتبة، ومن غير رقم أيام.
import { assertEquals, assertMatch, assertNotMatch } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { medicineRunOut, runOutWhen } from "./medicineRunOut.ts";
import { medicineDaysLeft, medicineLow } from "../../zad-brain/medicineStock.ts";
import { medicineRows } from "../../zad-core-intelligence/stockSignals.ts";

const med = (units: number | null, left = 2) =>
  ({ name: "كونكور", remaining_quantity: left, daily_dose_count: 1, units_per_dose: units, dose_times: "08:00", is_recurring: true });

Deno.test("unknown dose size: still low, but no number of days is said", () => {
  for (const u of [null, 0]) {
    assertEquals(medicineLow(med(u)), medicineLow(med(1)));
    assertEquals(medicineDaysLeft(med(u)), null);
    const r = medicineRunOut(med(u), "2026-12-26")!;
    assertEquals(r.daysKnown, false);
    assertMatch(runOutWhen(med(u), "2026-12-26"), /مش معروف بيكفي كام يوم/);
    const [row] = medicineRows([med(u)], "2026-12-26");
    assertEquals([row.status, row.days_left], ["as_needed", null]);
  }
});

Deno.test("known dose size still gives the days, and an empty box is known to be empty", () => {
  assertEquals(medicineDaysLeft(med(2, 4)), 2);
  assertNotMatch(runOutWhen(med(2, 4), "2026-12-26"), /مش معروف/);
  assertEquals(medicineDaysLeft(med(null, 0)), 0);
  assertEquals(medicineRunOut(med(null, 0), "2026-12-26")!.daysKnown, true);
});
