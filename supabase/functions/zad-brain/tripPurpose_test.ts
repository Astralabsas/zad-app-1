import { assertEquals } from "jsr:@std/assert@1";
import { hijriDate } from "../_shared/season.ts";
import { tripPurpose } from "./tripPurpose.ts";

const CAIRO = { country: "EG", city: "cairo" };
const MAKKAH = { country: "SA", city: "makkah" };
const RIYADH = { country: "SA", city: "riyadh" };
const MADINAH = { country: "SA", city: "madinah" };

Deno.test("home cases", () => {
  assertEquals(tripPurpose(CAIRO, CAIRO, new Date("2026-09-14T12:00:00Z"), "Africa/Cairo"), "home");
  // Makkah resident in Makkah during Hajj days => home.
  assertEquals(tripPurpose(MAKKAH, { country: "SA", city: "makkah" }, new Date("2026-05-26T12:00:00Z"), "Asia/Riyadh"), "home");
});

Deno.test("Cairo resident in Makkah during Hajj days => pilgrimage_hajj", () => {
  const now = new Date("2026-05-26T12:00:00Z"); // hijri 1447-12-9, Asia/Riyadh
  const h = hijriDate(now, "Asia/Riyadh");
  assertEquals(h?.year, 1447);
  assertEquals(h?.month, 12);
  assertEquals(h?.day, 9);
  assertEquals(tripPurpose(CAIRO, MAKKAH, now, "Asia/Riyadh"), "pilgrimage_hajj");
});

Deno.test("Riyadh resident in Makkah outside Hajj => pilgrimage_umrah (aliases)", () => {
  const now = new Date("2026-09-14T12:00:00Z");
  assertEquals(tripPurpose(RIYADH, MAKKAH, now, "Asia/Riyadh"), "pilgrimage_umrah");
  assertEquals(tripPurpose(RIYADH, { country: "SA", city: "Mecca" }, now, "Asia/Riyadh"), "pilgrimage_umrah");
  assertEquals(tripPurpose(RIYADH, { country: "SA", city: " MAKKAH " }, now, "Asia/Riyadh"), "pilgrimage_umrah");
});

Deno.test("Madinah visit", () => {
  assertEquals(tripPurpose(CAIRO, MADINAH, new Date("2026-09-14T12:00:00Z"), "Africa/Cairo"), "worship_visit");
  assertEquals(tripPurpose(MADINAH, { country: "SA", city: "medina" }, new Date("2026-09-14T12:00:00Z"), "Asia/Riyadh"), "home");
});

Deno.test("leisure", () => {
  const now = new Date("2026-09-14T12:00:00Z");
  assertEquals(tripPurpose(CAIRO, { country: "EG", city: "alexandria" }, now, "Africa/Cairo"), "leisure");
  assertEquals(tripPurpose(CAIRO, { country: "EG", city: "north_coast" }, now, "Africa/Cairo"), "leisure");
  assertEquals(tripPurpose(RIYADH, { country: "SA", city: "jeddah" }, now, "Asia/Riyadh"), "leisure");
});

Deno.test("unknown", () => {
  const now = new Date("2026-09-14T12:00:00Z");
  assertEquals(tripPurpose(CAIRO, { country: "EG", city: "" }, now, "Africa/Cairo"), "unknown");
  assertEquals(tripPurpose(CAIRO, { country: "EG", city: "tanta" }, now, "Africa/Cairo"), "unknown");
});
