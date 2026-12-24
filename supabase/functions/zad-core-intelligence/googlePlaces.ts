// Google Places (New) Nearby Search — أول مصدر لـ nearby_pois (٢٠٢٦-٠٩-٢٨).
// شروط Places: مابيتخزنش من الرد غير place_id، فالنتايج دي مابتتكتبش في أي كاش.
//
// المفاتيح بتتجرّب بالترتيب لحد واحد يرد: يوم ٢٠٢٦-٠٩-٢٩ كان `GOOGLE_MAPS_API_KEY` مرفوض
// من جوجل ("Requests to this API … SearchNearby are blocked" — مفتاح Maps مقيّد) والمالك ضاف
// `GOOGLE_PLACES_API_KEY` جنبه؛ مع «أول اسم موجود» المفتاح المرفوض كان هيفضل هو المستخدم.
// provider_health بيقول أنهي اسم اشتغل. المفتاح على السيرفر بس: الموبايل بيبعت نقطة تقريبية (٣ خانات) والرد
// مابيتخزنش (شروط Places)، وNearby Search بيتحاسب بعد حد شهري مجاني فعليه حصة يومية (zad_places_quota_take).
//
// null = فشل (مفتاح غلط، API مش مفعّل، شبكة) → nearby_pois بيكمّل على LocationIQ ثم Overpass.

import type { Week } from "./pharmacyRadar.ts";
import {
  authorizeGoogleSpend,
  type BudgetStore,
  checkRewardedAdGate,
  type RewardedAdGateInput,
} from "../_shared/budgetGuard.ts";

export const GOOGLE_PLACES_KEY_NAMES = [
  "GOOGLE_PLACES_API_KEY",
  "GOOGLE_MAPS_API_KEY",
  "GOOGLE_MAPS_KEY",
  "MAPS_API_KEY",
  "GOOGLE_API_KEY",
];

/** كل المفاتيح المتظبطة بالترتيب، من غير تكرار — `name` للتقارير بس، مش القيمة. */
export function googlePlacesKeys(env: (name: string) => string | undefined): Array<{ name: string; key: string }> {
  const out: Array<{ name: string; key: string }> = [];
  for (const name of GOOGLE_PLACES_KEY_NAMES) {
    const key = env(name)?.trim();
    if (key && !out.some((k) => k.key === key)) out.push({ name, key });
  }
  return out;
}

/** أنواع جوجل لكل tag الكلاينت بيبعته — نفس tags بتاعة LocationIQ. */
export const PLACE_TYPES: Record<string, string[]> = {
  supermarket: ["supermarket", "grocery_store", "convenience_store"],
  pharmacy: ["pharmacy", "drugstore"],
  // «انت جنب المطعم» (ZAD_PLAN ٤.١٨). LocationIQ عنده نفس الـtag.
  restaurant: ["restaurant", "fast_food_restaurant"],
};

export interface NearbyPlace {
  name: string;
  lat: number;
  lon: number;
  distance_meters: number;
}

function metres(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const r = 6_371_000;
  const rad = (d: number) => (d * Math.PI) / 180;
  const a = Math.sin(rad(lat2 - lat1) / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lon2 - lon1) / 2) ** 2;
  return Math.round(2 * r * Math.asin(Math.sqrt(a)));
}

/** صافية: رد searchNearby → محلات بأسماء وإحداثيات، الأقرب الأول. */
export function parseNearby(raw: unknown, lat: number, lon: number): NearbyPlace[] {
  const places = (raw as { places?: unknown })?.places;
  if (!Array.isArray(places)) return [];
  const out: NearbyPlace[] = [];
  for (const p of places) {
    const name = (p as { displayName?: { text?: unknown } })?.displayName?.text;
    const loc = (p as { location?: { latitude?: unknown; longitude?: unknown } })?.location;
    if (typeof name !== "string" || !name.trim()) continue;
    if (typeof loc?.latitude !== "number" || typeof loc?.longitude !== "number") continue;
    out.push({
      name: name.trim(),
      lat: loc.latitude,
      lon: loc.longitude,
      distance_meters: metres(lat, lon, loc.latitude, loc.longitude),
    });
  }
  return out.sort((a, b) => a.distance_meters - b.distance_meters);
}

export async function googleNearby(
  fetchImpl: typeof fetch,
  key: string,
  q: { lat: number; lon: number; tag: string; radius: number },
): Promise<NearbyPlace[] | null> {
  const types = PLACE_TYPES[q.tag];
  if (!types) return null;
  try {
    const res = await fetchImpl("https://places.googleapis.com/v1/places:searchNearby", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": key,
        // الحقلين دول بس — كل حقل زيادة بيرفع شريحة التسعير.
        "X-Goog-FieldMask": "places.displayName,places.location",
      },
      body: JSON.stringify({
        includedTypes: types,
        maxResultCount: 20,
        rankPreference: "DISTANCE",
        languageCode: "ar",
        locationRestriction: {
          circle: { center: { latitude: q.lat, longitude: q.lon }, radius: Math.min(Math.max(q.radius, 100), 50_000) },
        },
      }),
      signal: AbortSignal.timeout(10_000),
    });
    if (!res.ok) {
      console.error(`[CoreIntel] google places HTTP ${res.status}: ${(await res.text()).slice(0, 200)}`);
      return null;
    }
    return parseNearby(await res.json(), q.lat, q.lon);
  } catch (e) {
    console.error("[CoreIntel] google places failed:", (e as Error).message);
    return null;
  }
}

/** أول مفتاح يرد. `name` = اسم السر اللي اشتغل، null لو كلهم رفضوا. */
export async function googleNearbyAny(
  fetchImpl: typeof fetch,
  keys: Array<{ name: string; key: string }>,
  q: { lat: number; lon: number; tag: string; radius: number },
): Promise<{ places: NearbyPlace[]; name: string } | null> {
  for (const k of keys) {
    const places = await googleNearby(fetchImpl, k.key, q);
    if (places !== null) return { places, name: k.name };
  }
  return null;
}

/**
 * Budget-guarded wrapper around `googleNearbyAny` for `google_maps_paid` ($2.50 cap / $9.00 global cap).
 * Enforces Rewarded Ad gate (with Family Care exemption when `tag === "pharmacy"`), daily quota, and
 * fail-closed atomic budget check; returns null on denial so callers fall back cleanly to LocationIQ / OSM.
 */
export async function guardedGoogleNearby(
  deps: {
    fetch: typeof fetch;
    keys: Array<{ name: string; key: string }>;
    budgetStore: BudgetStore | null;
    adGate: RewardedAdGateInput;
    takeDailyQuota: () => Promise<boolean>;
    waiting: boolean;
  },
  q: { lat: number; lon: number; tag: string; radius: number },
): Promise<{ places: NearbyPlace[]; name: string } | null> {
  // فلوس الخرايط للي مستني الرد بس؛ الخلفية بتاخد المصدر المجاني.
  if (!deps.waiting || deps.keys.length === 0) return null;
  if (!checkRewardedAdGate(deps.adGate).allowed) return null;
  const quotaOk = await deps.takeDailyQuota().catch(() => false);
  if (!quotaOk) return null;
  const budget = await authorizeGoogleSpend(deps.budgetStore, {
    bucket: "google_maps_paid",
    adGate: deps.adGate,
  });
  if (!budget.allowed) return null;
  return await googleNearbyAny(deps.fetch, deps.keys, q);
}

export interface GoogleHoursPlace {
  place_id: string;
  name: string;
  lat: number;
  lon: number;
  phone: string | null;
  openNow: boolean | null;
  week: Week | null;
}

/** أيام Google من الحد (0)؛ أيامنا من الاتنين. فترة واحدة من غير قفل = ٢٤ ساعة. */
export function googleWeek(periods: unknown): Week | null {
  if (!Array.isArray(periods) || periods.length === 0) return null;
  type Point = { day?: number; hour?: number; minute?: number };
  if (periods.length === 1 && !periods[0]?.close) return Array.from({ length: 7 }, () => [[0, 1440]]);
  const week: Week = Array.from({ length: 7 }, () => []);
  for (const p of periods as Array<{ open?: Point; close?: Point }>) {
    if (!p.open || !p.close) return null;
    const day = ((p.open.day ?? 0) + 6) % 7;
    const from = (p.open.hour ?? 0) * 60 + (p.open.minute ?? 0);
    let to = (p.close.hour ?? 0) * 60 + (p.close.minute ?? 0);
    to += (((p.close.day ?? 0) - (p.open.day ?? 0) + 7) % 7) * 1440;
    if (to <= from) to += 1440;
    week[day].push([from, Math.min(to, 2880)]);
  }
  return week;
}

export function parseHoursPlaces(raw: unknown): GoogleHoursPlace[] {
  const places = (raw as { places?: unknown })?.places;
  if (!Array.isArray(places)) return [];
  const out: GoogleHoursPlace[] = [];
  for (const p of places) {
    const name = p?.displayName?.text;
    const lat = p?.location?.latitude, lon = p?.location?.longitude;
    if (typeof p?.id !== "string" || typeof name !== "string" || typeof lat !== "number" || typeof lon !== "number") continue;
    const openNow = p?.currentOpeningHours?.openNow;
    out.push({
      place_id: p.id,
      name: name.trim(),
      lat,
      lon,
      phone: typeof p.nationalPhoneNumber === "string" ? p.nationalPhoneNumber.replace(/[^\d+]/g, "") : null,
      openNow: typeof openNow === "boolean" ? openNow : null,
      week: googleWeek(p?.regularOpeningHours?.periods),
    });
  }
  return out;
}

/** صيدليات بمواعيدها وتليفونها (Nearby Search Enterprise، المجاني حوالي ألف في الشهر). أول مفتاح يرد. */
export async function googlePharmacyHours(
  fetchImpl: typeof fetch,
  keys: Array<{ name: string; key: string }>,
  q: { lat: number; lon: number; radius: number },
): Promise<GoogleHoursPlace[] | null> {
  for (const k of keys) {
    try {
      const res = await fetchImpl("https://places.googleapis.com/v1/places:searchNearby", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-Goog-Api-Key": k.key,
          "X-Goog-FieldMask": "places.id,places.displayName,places.location,places.nationalPhoneNumber," +
            "places.currentOpeningHours.openNow,places.regularOpeningHours.periods",
        },
        body: JSON.stringify({
          includedTypes: PLACE_TYPES.pharmacy,
          maxResultCount: 20,
          rankPreference: "DISTANCE",
          languageCode: "ar",
          locationRestriction: { circle: { center: { latitude: q.lat, longitude: q.lon }, radius: q.radius } },
        }),
        signal: AbortSignal.timeout(10_000),
      });
      if (!res.ok) {
        console.error(`[CoreIntel] google hours HTTP ${res.status}`);
        await res.body?.cancel();
        continue;
      }
      return parseHoursPlaces(await res.json());
    } catch (e) {
      console.error("[CoreIntel] google hours failed:", (e as Error).message);
    }
  }
  return null;
}
