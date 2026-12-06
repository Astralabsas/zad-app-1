// صورة الأكلة من Pexels مع كاش عالمي في Postgres (zad_dish_images، بند ٥٦).
//
// الشكل: اسم الأكلة ⇒ مفتاح مطبّع ⇒ الكاش ⇒ (لو فاضي أو قديم) Pexels ⇒ الكاش تاني. الإصابة بتعيش ٣٠ يوم، و«مفيش نتيجة» يوم واحد
// عشان الأكلة الغريبة ماتحرقش كوتة كل مرة. من غير مفتاح Pexels: null من غير أي نداء ومن غير ما نكتب «مفيش» في الكاش
// (المفتاح ممكن يتحط بعدين). الـfetch والمخزن بيتبعتوا من برّه عشان التست.
//
// Pexels: الترويسة `Authorization: <key>` خام من غير بادئة. الاستشهاد (المصوّر ولينكه ولينك الصورة) بيتخزّن ويرجع مع الصورة.

import { toFoodSearchTerm } from "./foodImageQuery.ts";

export const HIT_TTL_MS = 30 * 24 * 60 * 60 * 1000;
export const MISS_TTL_MS = 24 * 60 * 60 * 1000;

export interface DishImage {
  url: string;
  thumb_url: string | null;
  photographer: string;
  photographer_url: string | null;
  photo_url: string;
}

export interface DishImageRow {
  name_key: string;
  found: boolean;
  image_url: string | null;
  thumb_url: string | null;
  photographer: string | null;
  photographer_url: string | null;
  photo_url: string | null;
  fetched_at: string;
}

export interface DishImageStore {
  get(nameKey: string): Promise<DishImageRow | null>;
  put(row: DishImageRow): Promise<void>;
}

/** المفتاح: حروف صغيرة، مسافات مقصوصة ومتوحّدة، ومقصوص لـ١٢٠. فاضي = ما فيش أكلة. */
export function normalizeDishName(name: unknown): string {
  return String(name ?? "").replace(/\s+/g, " ").trim().toLowerCase().slice(0, 120).trim();
}

function httpsOrNull(v: unknown): string | null {
  return typeof v === "string" && /^https:\/\//.test(v) && v.length <= 600 ? v : null;
}

function rowToImage(row: DishImageRow): DishImage | null {
  if (!row.found || !row.image_url || !row.photographer || !row.photo_url) return null;
  return {
    url: row.image_url,
    thumb_url: row.thumb_url,
    photographer: row.photographer,
    photographer_url: row.photographer_url,
    photo_url: row.photo_url,
  };
}

/** أول صورة من الرد ليها رابط وصاحب ولينك صفحة. */
export function pickPhoto(data: unknown): DishImage | null {
  const photos = (data as { photos?: unknown })?.photos;
  if (!Array.isArray(photos)) return null;
  for (const p of photos) {
    const src = (p as { src?: Record<string, unknown> })?.src ?? {};
    const url = httpsOrNull(src.landscape) ?? httpsOrNull(src.large) ?? httpsOrNull(src.original);
    const photographer = String((p as { photographer?: unknown })?.photographer ?? "").trim().slice(0, 120);
    const photoUrl = httpsOrNull((p as { url?: unknown })?.url);
    if (!url || !photographer || !photoUrl) continue;
    return {
      url,
      thumb_url: httpsOrNull(src.tiny) ?? httpsOrNull(src.small) ?? httpsOrNull(src.medium),
      photographer,
      photographer_url: httpsOrNull((p as { photographer_url?: unknown })?.photographer_url),
      photo_url: photoUrl,
    };
  }
  return null;
}

export interface LookupOptions {
  store: DishImageStore;
  apiKey: string;
  fetchFn?: typeof fetch;
  now?: () => number;
}

/** الصورة (أو null). مابترميش: أي فشل = null. */
export async function lookupDishImage(name: unknown, opts: LookupOptions): Promise<DishImage | null> {
  const key = normalizeDishName(name);
  if (!key || !opts.apiKey) return null;
  const now = (opts.now ?? Date.now)();

  try {
    const row = await opts.store.get(key);
    if (row) {
      const age = now - Date.parse(row.fetched_at);
      if (age >= 0 && age < (row.found ? HIT_TTL_MS : MISS_TTL_MS)) return rowToImage(row);
    }
  } catch (e) {
    console.warn("[dishImage] cache read failed:", (e as Error).message);
  }

  let image: DishImage | null;
  try {
    // الاسم عربي غالباً: toFoodSearchTerm بيحوّله لكلمة بحث إنجليزية لو يعرفه، وإلا بنبحث بالاسم زي ما هو.
    const term = toFoodSearchTerm(key) || key;
    const resp = await (opts.fetchFn ?? fetch)(
      "https://api.pexels.com/v1/search?per_page=5&orientation=landscape&query=" + encodeURIComponent(term),
      { headers: { Authorization: opts.apiKey }, signal: AbortSignal.timeout(6000) },
    );
    // فشل Pexels (كوتة 429، 401، شبكة) مش «مفيش نتيجة»: مانكتبش في الكاش.
    if (!resp.ok) {
      console.warn(`[dishImage] pexels ${resp.status} for "${key}"`);
      return null;
    }
    image = pickPhoto(await resp.json());
  } catch (e) {
    console.warn("[dishImage] pexels lookup failed:", (e as Error).message);
    return null;
  }

  try {
    await opts.store.put({
      name_key: key,
      found: image !== null,
      image_url: image?.url ?? null,
      thumb_url: image?.thumb_url ?? null,
      photographer: image?.photographer ?? null,
      photographer_url: image?.photographer_url ?? null,
      photo_url: image?.photo_url ?? null,
      fetched_at: new Date(now).toISOString(),
    });
  } catch (e) {
    console.warn("[dishImage] cache write failed:", (e as Error).message);
  }
  return image;
}
