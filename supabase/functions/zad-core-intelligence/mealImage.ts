// صورة الوصفة من Pexels (كارت الوصفة و`pexels_image`). برّه index.ts عشان تتختبر من غير Deno.serve.

import { foodFallbackUrl, looksLikeFoodAlt, toFoodSearchTerm } from "./foodImageQuery.ts";

export interface MealImageDeps {
  apiKey: string;
  fetchFn?: typeof fetch;
  cacheGet: (key: string) => Promise<Record<string, unknown> | null>;
  cacheSet: (key: string, action: string, response: Record<string, unknown>) => Promise<void>;
}

/** مفتاح الكاش اتغيّر مع مزوّد الصور: الروابط المخزّنة من Unsplash لسه صالحة بس بتبقى
 * لصور تانية خالص، ومفيش سبب نورّثها لمزوّد جديد. `meal_image_v2:` بيخلي الكاش القديم
 * يموت لوحده بالـ TTL بدل ما يحتاج مسح يدوي. */
export async function mealImage(keyword: string, deps: MealImageDeps): Promise<{ thumb: string; regular: string } | null> {
  const { apiKey, fetchFn = fetch, cacheGet, cacheSet } = deps;
  const q = keyword.trim().toLowerCase();
  if (!q) return null;
  // No key configured is not "no picture" any more — a generic food photo beats a card
  // that renders an empty box with a cutlery icon on it.
  if (!apiKey) {
    const url = foodFallbackUrl(q);
    return { thumb: url, regular: url };
  }

  // Cache on the raw term but search on the normalized one: "مطبخ" and "مطبخ " should
  // share an entry, while what actually reaches Pexels is "home cooked meal food".
  const searchTerm = toFoodSearchTerm(q);
  const cacheKey = "meal_image_v3:" + q;
  const cached = await cacheGet(cacheKey);
  if (cached && typeof (cached as Record<string, unknown>).regular === "string") {
    return cached as { thumb: string; regular: string };
  }
  if (!searchTerm) {
    const url = foodFallbackUrl(q);
    return { thumb: url, regular: url };
  }

  try {
    const url = "https://api.pexels.com/v1/search?per_page=8&orientation=landscape&query=" +
      encodeURIComponent(searchTerm);
    const resp = await fetchFn(url, {
      headers: { "Authorization": apiKey },
      signal: AbortSignal.timeout(6000),
    });
    if (!resp.ok) {
      // A quota or key refusal is not «no picture»: null here was cached for 6 hours inside the
      // meal_suggestions answer (and kept on the phone). The stand-in is not cached, so the next ask retries.
      console.warn(`[CoreIntel] pexels ${resp.status} for "${q}"`);
      const fallback = foodFallbackUrl(q);
      return { thumb: fallback, regular: fallback };
    }
    const data = await resp.json();
    // Was `photos[0]`, whatever it happened to be. Pexels never answers "nothing" — it
    // answers with the closest thing it has, which is how "مطبخ" produced an empty
    // kitchen and "لبن ومية" produced a lake. Walk the results and take the first one
    // whose own alt text does not say it is something else.
    const photos: Array<Record<string, any>> = Array.isArray(data?.photos) ? data.photos : [];
    let regular: string | undefined;
    let src: Record<string, any> | undefined;
    for (const photo of photos) {
      const candidateSrc = photo?.src;
      const candidate = candidateSrc?.landscape ?? candidateSrc?.large ?? candidateSrc?.original;
      if (!candidate) continue;
      if (looksLikeFoodAlt(photo?.alt)) {
        regular = String(candidate);
        src = candidateSrc;
        break;
      }
    }
    if (!regular) {
      console.warn(`[CoreIntel] pexels had ${photos.length} results for "${searchTerm}", none read as food`);
      const fallback = foodFallbackUrl(q);
      const out = { thumb: fallback, regular: fallback };
      await cacheSet(cacheKey, "meal_image", out);
      return out;
    }
    const out = {
      thumb: String(src?.tiny ?? src?.small ?? src?.medium ?? regular),
      regular,
    };
    await cacheSet(cacheKey, "meal_image", out);
    return out;
  } catch (e) {
    console.warn(`[CoreIntel] pexels lookup failed for "${q}":`, (e as Error).message);
    const fallback = foodFallbackUrl(q);
    return { thumb: fallback, regular: fallback };
  }
}
