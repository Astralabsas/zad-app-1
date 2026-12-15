import { assertEquals } from "jsr:@std/assert@1";
import { loadPrayerMode, PRAYER_NUDGE_MOMENTS, prayerModeOn } from "./prayerMode.ts";
import { CLIENT_MOMENTS } from "./voiceMoments.ts";

Deno.test("only an explicit false closes the prayer nudges (null = not asked = today's behaviour)", () => {
  assertEquals(prayerModeOn(true), true);
  assertEquals(prayerModeOn(null), true);
  assertEquals(prayerModeOn(false), false);
});

Deno.test("every gated moment is a client moment, and the others are not gated", () => {
  for (const m of PRAYER_NUDGE_MOMENTS) assertEquals(CLIENT_MOMENTS.has(m), true);
  assertEquals(PRAYER_NUDGE_MOMENTS.has("morning_greeting"), false);
});

Deno.test("loadPrayerMode reads the column and fails closed", async () => {
  const mk = (v: unknown) => ({ from: () => ({ select: () => ({ eq: () => ({ maybeSingle: () => Promise.resolve({ data: { prayer_mode: v } }) }) }) }) });
  assertEquals(await loadPrayerMode(mk(true), "u"), true);
  assertEquals(await loadPrayerMode(mk(null), "u"), true);
  assertEquals(await loadPrayerMode(mk(false), "u"), false);
  assertEquals(await loadPrayerMode({ from: () => { throw new Error("x"); } }, "u"), false);
});
