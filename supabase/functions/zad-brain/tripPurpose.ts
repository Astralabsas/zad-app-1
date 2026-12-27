// plan 4.19: صنّف غرض الرحلة (بيت/حج/عمرة/زيارة/ترفيه/غير معروف) من مكان البيت والمكان الحالي والتاريخ الهجري.
import { hijriDate } from "../_shared/season.ts";

export type TripPurpose =
  | "home"
  | "pilgrimage_hajj"
  | "pilgrimage_umrah"
  | "worship_visit"
  | "leisure"
  | "unknown";

export interface PlaceCtx { country: string; city: string } // ISO-2 country, city as a lowercase latin key

export const HOLY_CITIES: Readonly<Record<string, "makkah" | "madinah">> = {
  makkah: "makkah",
  mecca: "makkah",
  madinah: "madinah",
  medina: "madinah",
};

export const LEISURE_CITIES: ReadonlySet<string> = new Set([
  "alexandria",
  "north_coast",
  "sahel",
  "hurghada",
  "sharm",
  "ain_sokhna",
  "dahab",
  "marsa_matruh",
  "abha",
  "taif",
  "alula",
  "jeddah",
]);

function norm(s: string): string {
  return s.trim().toLowerCase();
}

export function tripPurpose(
  home: PlaceCtx,
  here: PlaceCtx,
  now: Date,
  timeZone: string,
): TripPurpose {
  const homeCity = norm(home.city);
  const hereCity = norm(here.city);

  if (!homeCity || !hereCity) return "unknown";

  const hereHoly = HOLY_CITIES[hereCity];
  const homeHoly = HOLY_CITIES[homeCity];

  // 1) Same city key as home => home (resident). Also treat holy-city aliases as same home.
  if (homeCity === hereCity) return "home";
  if (homeHoly && hereHoly && homeHoly === hereHoly) return "home";

  // 2) Makkah (any alias) and home city is not Makkah.
  if (hereHoly === "makkah" && homeHoly !== "makkah") {
    const h = hijriDate(now, timeZone);
    if (h && h.month === 12 && h.day >= 8 && h.day <= 13) return "pilgrimage_hajj";
    return "pilgrimage_umrah";
  }

  // 3) Madinah (alias) and home is not Madinah.
  if (hereHoly === "madinah" && homeHoly !== "madinah") return "worship_visit";

  // 4) Leisure cities.
  if (LEISURE_CITIES.has(hereCity)) return "leisure";

  // 5) Anything else.
  return "unknown";
}
