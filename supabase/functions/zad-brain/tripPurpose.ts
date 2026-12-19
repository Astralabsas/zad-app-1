/**
 * Plan 4.19 (Zad): Trip purpose classifier
 * يحدد سبب الرحلة (بيت، حج، عمرة، زيارة دينية، ترفيه) بناءً على الموقع والتوقيت.
 */

import { normalizeCity } from "../_shared/cityContext.ts";
import { hijriDate } from "../_shared/season.ts";

export type TripPurpose = "home" | "pilgrimage_hajj" | "pilgrimage_umrah" | "worship_visit" | "leisure" | "unknown";

export interface PlaceCtx {
  country: string;
  city: string;
}

// zad_user_city بيخزن الاسم زي ما المزوّد قاله، وغالباً بالعربي: المفاتيح العربي هنا بعد normalizeCity.
export const HOLY_CITIES: Readonly<Record<string, "makkah" | "madinah">> = {
  "makkah": "makkah",
  "mecca": "makkah",
  "madinah": "madinah",
  "medina": "madinah",
  "مكه": "makkah",
  "مكه المكرمه": "makkah",
  "مدينه المنوره": "madinah",
};

export const LEISURE_CITIES: ReadonlySet<string> = new Set([
  "alexandria",
  "north coast",
  "sahel",
  "hurghada",
  "sharm",
  "sharm el sheikh",
  "ain sokhna",
  "dahab",
  "marsa matruh",
  "abha",
  "taif",
  "alula",
  "jeddah",
  "اسكندريه",
  "ساحل الشمالي",
  "غردقه",
  "شرم الشيخ",
  "عين السخنه",
  "دهب",
  "مرسي مطروح",
  "ابها",
  "طائف",
  "علا",
  "جده",
]);

export function tripPurpose(home: PlaceCtx, here: PlaceCtx, now: Date, timeZone: string): TripPurpose {
  // Aliases fold to one name, so a "mecca" resident in "makkah" is home.
  const key = (c: unknown) => {
    const k = normalizeCity(String(c ?? "").replace(/_/g, " "));
    return HOLY_CITIES[k] ?? k;
  };
  const homeCity = key(home?.city);
  const hereCity = key(here?.city);
  const homeCountry = String(home?.country ?? "").trim().toUpperCase();
  const hereCountry = String(here?.country ?? "").trim().toUpperCase();

  // 5. Empty/unknown city on either side => "unknown"
  if (!homeCity || !hereCity) {
    return "unknown";
  }

  // 1. Same country AND same city (case-insensitive, trimmed) as home => "home"
  if (homeCountry === hereCountry && homeCity === hereCity) {
    return "home";
  }

  // Check if current city is a holy city
  const holyCity = HOLY_CITIES[hereCity];

  // 2. here.city is Makkah (any alias) and home city is not Makkah
  if (holyCity === "makkah") {
    const h = hijriDate(now, timeZone);
    if (h) {
      // hijri month 12, day 8..13 => "pilgrimage_hajj"
      if (h.month === 12 && h.day >= 8 && h.day <= 13) {
        return "pilgrimage_hajj";
      }
    }
    // otherwise => "pilgrimage_umrah"
    return "pilgrimage_umrah";
  }

  // 3. here.city is Madinah (alias) and home is not Madinah => "worship_visit"
  if (holyCity === "madinah") {
    return "worship_visit";
  }

  // 4. here.city in LEISURE_CITIES => "leisure"
  if (LEISURE_CITIES.has(hereCity)) {
    return "leisure";
  }

  // Anything else => "unknown"
  return "unknown";
}
