// ٧٫٥: «أقول ولا أسكت» على اللحظات الاختيارية، وعمره على الأمان.
import { assertEquals } from "jsr:@std/assert@1";
import { CIRCUMSTANCE_OPTIONAL_MOMENTS, GLUCOSE_MOMENTS, momentWorth, NEVER_HELD_MOMENTS, URGENT_MOMENTS } from "./voiceMoments.ts";

// ساعات رد: بيرد الضهر بس.
const noonOnly = Array.from({ length: 24 }, (_, h) => (h === 12 ? 40 : 0));

Deno.test("a quiet day speaks; a crowded day at a dead hour stays silent", () => {
  assertEquals(momentWorth("ignored_days", 0, null, 12), null);
  assertEquals(momentWorth("ignored_days", 3, noonOnly, 18), "low_value");
  // The money story weighs more than a light nudge.
  assertEquals(momentWorth("weekly_money_story", 3, noonOnly, 12), null);
  // The phone asked for it: an answer, not an interruption.
  assertEquals(momentWorth("tasbiha_reminder", 9, noonOnly, 3), null);
});

Deno.test("safety is never silenced, whatever the day looks like", () => {
  const safety = new Set([...NEVER_HELD_MOMENTS, ...URGENT_MOMENTS, ...GLUCOSE_MOMENTS, "dose_due", "family_dose_missed", "family_zone_exit"]);
  for (const moment of safety) {
    assertEquals(momentWorth(moment, 99, noonOnly, 3), null, moment);
    assertEquals(CIRCUMSTANCE_OPTIONAL_MOMENTS.has(moment), false, moment);
  }
});
