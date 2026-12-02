import { assert, assertEquals } from "jsr:@std/assert@1";
import { essentialAccuracy, measure } from "./stockForecastMeasure.ts";
import { medicineRunOut } from "./medicineRunOut.ts";

// الأرقام المسجّلة في docs/agent/E15_FORECAST_MEASUREMENT.md. لو الكود اتغيّر والأرقام اتحركت، التست بيقع وتتحدّث الدوك.

Deno.test("measurement is deterministic (same seeds, same numbers)", () => {
  assertEquals(measure(["medicine"], "dose"), measure(["medicine"], "dose"));
});

Deno.test("food and drink: the cycle method beats TSB; calibrated TSB is not better than the default (flag stays closed)", () => {
  const tsb = measure(["food", "drink"], "tsb");
  const cal = measure(["food", "drink"], "tsb_calibrated");
  const cycle = measure(["food", "drink"], "cycle");
  assertEquals(tsb.mape, 1.386);
  assertEquals(cal.mape, 1.83);
  assertEquals(cycle.mape, 0.426);
  assert(cal.mape! >= tsb.mape!, "calibration must not be opened: it is worse here");
  assert(cycle.mape! < tsb.mape!);
});

Deno.test("medicine: by-dose beats the generic rate, and says nothing for as-needed medicine (no schedule)", () => {
  const dose = measure(["medicine"], "dose");
  const tsb = measure(["medicine"], "tsb");
  const cal = measure(["medicine"], "tsb_calibrated");
  assertEquals(dose.mape, 0.09);
  assertEquals(tsb.mape, 0.54);
  assertEquals(cal.mape, 0.619);
  assert(dose.mape! < tsb.mape!);
  assert(cal.mape! >= tsb.mape!);
  assert(dose.coverage < 1, "as-needed medicine has no dose schedule, so by-dose must stay silent for it");
});

Deno.test("a fixed course: stock divided by doses is exactly the course days", () => {
  // مضاد حيوي ٣ مرات × ٧ أيام = ٢١ قرص.
  assertEquals(medicineRunOut({ remaining_quantity: 21, daily_dose_count: 3, units_per_dose: 1 }, "2026-01-01")?.daysLeft, 7);
  // أخد جرعتين النهارده: الرصيد ١٩ ← ٦ أيام كاملة، يعني الكورس مش هيكمّل ولازم تنبيه.
  assertEquals(medicineRunOut({ remaining_quantity: 19, daily_dose_count: 3, units_per_dose: 1 }, "2026-01-01")?.daysLeft, 6);
});

Deno.test("necessary vs impulse classification on frequent items is the recorded accuracy", () => {
  const e = essentialAccuracy();
  assertEquals(e.n, 50);
  assertEquals(e.accuracy, 0.6);
});
