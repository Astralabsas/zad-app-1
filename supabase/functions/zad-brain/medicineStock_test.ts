import { assert, assertEquals } from "jsr:@std/assert@1";
import { medicineArrivalLine, medicineDaysLeft, medicineLow } from "./medicineStock.ts";

Deno.test("days left counts units per dose, not just doses", () => {
  assertEquals(medicineDaysLeft({ remaining_quantity: 20, daily_dose_count: 2, units_per_dose: 1 }), 10);
  assertEquals(medicineDaysLeft({ remaining_quantity: 20, daily_dose_count: 2, units_per_dose: 2 }), 5);
  assertEquals(medicineDaysLeft({ remaining_quantity: 7, daily_dose_count: 2, units_per_dose: 1 }), 3); // 3.5 → whole days
});

Deno.test("no stock recorded or no schedule → no days figure", () => {
  assertEquals(medicineDaysLeft({ remaining_quantity: null, daily_dose_count: 2 }), null);
  assertEquals(medicineDaysLeft({ remaining_quantity: 10, daily_dose_count: null }), null);
  assertEquals(medicineDaysLeft({ remaining_quantity: 10, daily_dose_count: 0 }), null);
});

Deno.test("low at the reorder point: 5 days of use, inclusive", () => {
  assertEquals(medicineLow({ remaining_quantity: 10, daily_dose_count: 2 }), true); // exactly 5 days
  assertEquals(medicineLow({ remaining_quantity: 11, daily_dose_count: 2 }), false);
  // Two pills a dose: 18 pills is only 4.5 days.
  assertEquals(medicineLow({ remaining_quantity: 18, daily_dose_count: 2, units_per_dose: 2 }), true);
  assertEquals(medicineLow({ remaining_quantity: 18, daily_dose_count: 2, units_per_dose: 1 }), false);
});

Deno.test("run out is low even without a schedule; no stock recorded is never low", () => {
  assertEquals(medicineLow({ remaining_quantity: 0, daily_dose_count: null }), true);
  assertEquals(medicineLow({ remaining_quantity: 3, daily_dose_count: null }), false);
  assertEquals(medicineLow({ remaining_quantity: null, daily_dose_count: 3 }), false);
});

Deno.test("an unknown or zero dose size gives no day count, and is still low on time", () => {
  assertEquals(medicineDaysLeft({ remaining_quantity: 6, daily_dose_count: 3, units_per_dose: 0 }), null);
  assertEquals(medicineLow({ remaining_quantity: 6, daily_dose_count: 3, units_per_dose: 0 }), true);
  assertEquals(medicineLow({ remaining_quantity: -2, daily_dose_count: 1 }), true);
});

Deno.test("arrival line: whose medicine and how long it lasts, and the day count survives a long name", () => {
  const m = (remaining_quantity: number | null, name = "كونكور") => ({ name, remaining_quantity, daily_dose_count: 1, units_per_dose: 1 });
  assertEquals(medicineArrivalLine(m(2), "جدو"), "كونكور (جدو): فاضله يومين");
  assertEquals(medicineArrivalLine(m(1), null), "كونكور: فاضله يوم");
  assertEquals(medicineArrivalLine(m(5), null), "كونكور: فاضله 5 أيام");
  assertEquals(medicineArrivalLine({ ...m(1), daily_dose_count: 2 }, null), "كونكور: فاضله أقل من يوم");
  assertEquals(medicineArrivalLine({ ...m(0), daily_dose_count: null }, null), "كونكور: خلص");
  assertEquals(medicineArrivalLine({ ...m(2), units_per_dose: null }, null), "كونكور: قرب يخلص");
  const long = medicineArrivalLine({ ...m(1, "x".repeat(90)), daily_dose_count: 2 }, "ص".repeat(40));
  assert(long.length <= 60 && long.endsWith("فاضله أقل من يوم"));
});
