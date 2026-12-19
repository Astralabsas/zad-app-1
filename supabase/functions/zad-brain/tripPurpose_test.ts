/**
 * Tests for tripPurpose.ts
 */

import { assertEquals } from "jsr:@std/assert@1";
import { tripPurpose, PlaceCtx } from "./tripPurpose.ts";
import { hijriDate } from "../_shared/season.ts";

const CAIRO: PlaceCtx = { country: "EG", city: "cairo" };
const RIYADH: PlaceCtx = { country: "SA", city: "riyadh" };
const MAKKAH: PlaceCtx = { country: "SA", city: "makkah" };
const MADINAH: PlaceCtx = { country: "SA", city: "madinah" };
const TZ_SAUDI = "Asia/Riyadh";

Deno.test("Cairo resident in Cairo => home", () => {
  const result = tripPurpose(CAIRO, CAIRO, new Date(), TZ_SAUDI);
  assertEquals(result, "home");
});

Deno.test("Makkah resident in Makkah during Hajj days => home", () => {
  // 2026-05-26 is Hijri 1447-12-09
  const now = new Date("2026-05-26T12:00:00Z");
  const result = tripPurpose(MAKKAH, MAKKAH, now, TZ_SAUDI);
  assertEquals(result, "home");
});

Deno.test("Cairo resident in Makkah on 2026-05-26 (Hijri 12-09) => pilgrimage_hajj", () => {
  const now = new Date("2026-05-26T12:00:00Z");
  const h = hijriDate(now, TZ_SAUDI);
  assertEquals(h?.month, 12, "Must be month 12");
  assertEquals(h?.day, 9, "Must be day 9");
  
  const result = tripPurpose(CAIRO, MAKKAH, now, TZ_SAUDI);
  assertEquals(result, "pilgrimage_hajj");
});

Deno.test("Riyadh resident in Makkah on 2026-09-14 => pilgrimage_umrah", () => {
  const now = new Date("2026-09-14T12:00:00Z");
  const h = hijriDate(now, TZ_SAUDI);
  // Ensure it's not Hajj (not month 12 day 8..13)
  const isHajj = h?.month === 12 && h?.day! >= 8 && h?.day! <= 13;
  assertEquals(isHajj, false, "Should not be Hajj days");

  const result = tripPurpose(RIYADH, MAKKAH, now, TZ_SAUDI);
  assertEquals(result, "pilgrimage_umrah");
});

Deno.test("Aliases: 'Mecca' and ' MAKKAH ' should work", () => {
  const now = new Date("2026-09-14T12:00:00Z");
  assertEquals(tripPurpose(RIYADH, { country: "SA", city: "Mecca" }, now, TZ_SAUDI), "pilgrimage_umrah");
  assertEquals(tripPurpose(RIYADH, { country: "SA", city: " MAKKAH " }, now, TZ_SAUDI), "pilgrimage_umrah");
});

Deno.test("Cairo resident in Madinah => worship_visit", () => {
  const result = tripPurpose(CAIRO, MADINAH, new Date(), TZ_SAUDI);
  assertEquals(result, "worship_visit");
});

Deno.test("Madinah resident in Madinah => home", () => {
  const result = tripPurpose(MADINAH, MADINAH, new Date(), TZ_SAUDI);
  assertEquals(result, "home");
});

Deno.test("Cairo resident in alexandria / north_coast => leisure", () => {
  assertEquals(tripPurpose(CAIRO, { country: "EG", city: "alexandria" }, new Date(), "Africa/Cairo"), "leisure");
  assertEquals(tripPurpose(CAIRO, { country: "EG", city: "north_coast" }, new Date(), "Africa/Cairo"), "leisure");
});

Deno.test("Riyadh resident in jeddah => leisure", () => {
  const result = tripPurpose(RIYADH, { country: "SA", city: "jeddah" }, new Date(), TZ_SAUDI);
  assertEquals(result, "leisure");
});

Deno.test("Empty here.city => unknown", () => {
  const result = tripPurpose(CAIRO, { country: "EG", city: "" }, new Date(), TZ_SAUDI);
  assertEquals(result, "unknown");
});

Deno.test("Unknown city 'tanta' => unknown", () => {
  const result = tripPurpose(CAIRO, { country: "EG", city: "tanta" }, new Date(), TZ_SAUDI);
  assertEquals(result, "unknown");
});

Deno.test("aliases fold: a 'mecca' resident in 'Makkah' is home; null city never throws", () => {
  const now = new Date("2026-05-26T12:00:00Z");
  assertEquals(tripPurpose({ country: "SA", city: "mecca" }, { country: "SA", city: "Makkah" }, now, "Asia/Riyadh"), "home");
  assertEquals(tripPurpose({ country: "SA", city: "medina" }, { country: "SA", city: "madinah" }, now, "Asia/Riyadh"), "home");
  // deno-lint-ignore no-explicit-any
  assertEquals(tripPurpose({ country: "EG", city: null as any }, { country: "SA", city: "makkah" }, now, "Asia/Riyadh"), "unknown");
});

Deno.test("tripPurpose: an English city name written with a space is recognised", () => {
  const home = { country: "EG", city: "Cairo" };
  for (const city of ["Ain Sokhna", "ain_sokhna", "Sharm El Sheikh", "العين السخنة"]) {
    assertEquals(tripPurpose(home, { country: "EG", city }, new Date("2026-12-18T10:00:00Z"), "Africa/Cairo"), "leisure", city);
  }
});
