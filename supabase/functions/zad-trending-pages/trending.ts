// بند ٥٢: تجميع الهاشتاجات الرائجة العامة لكل بلد من ناتج Apify. نقي. مفيش بيانات أفراد: بنحتفظ باسم الهاشتاج وعدّه بس
// (مش المؤلف ولا النص ولا الفيديو). ومفيش أي حاجة عن عميل بتتبعت للسكرابر: المدخل هاشتاجات عامة ثابتة لكل بلد.
import { type Category, categoryOf } from "../_shared/popularStores.ts";

export const COUNTRIES = ["EG", "SA"] as const;
export type Country = typeof COUNTRIES[number];
export type Source = "tiktok" | "instagram";

/** بذور عامة صغيرة (≤ ٣) لكل بلد. الأكتور بيرجّع منشورات عليها، ومنها بنطلّع الهاشتاجات المصاحبة. */
export const SEEDS: Record<Country, string[]> = {
  EG: ["عروض_مصر", "تخفيضات", "تسوق_اونلاين"],
  SA: ["عروض_السعودية", "تخفيضات", "تسوق_اونلاين"],
};

/** حدود صارمة للتشغيلة: نداء واحد لكل (بلد × مصدر)، وعدد عناصر صغير. */
export const ITEM_LIMIT = 30;
export const KEEP_PER_SOURCE = 10;

export const ACTORS: Record<Source, string> = {
  tiktok: "clockworks~tiktok-scraper",
  instagram: "apify~instagram-hashtag-scraper",
};

export function actorInput(source: Source, country: Country): Record<string, unknown> {
  const hashtags = SEEDS[country];
  return source === "tiktok"
    ? { hashtags, resultsPerPage: ITEM_LIMIT, shouldDownloadVideos: false, shouldDownloadCovers: false }
    : { hashtags, resultsType: "posts", resultsLimit: ITEM_LIMIT };
}

export interface TrendingRow {
  country: Country;
  source: Source;
  kind: "hashtag";
  handle: string;
  name: string;
  url: string;
  category: Category;
  rank: number;
  score: number;
  is_active: true;
  updated_at: string;
}

const tagName = (x: unknown): string => {
  const raw = typeof x === "string" ? x : x && typeof x === "object" ? String((x as { name?: unknown }).name ?? "") : "";
  return raw.replace(/^#/, "").trim().toLowerCase();
};

const VALID = /^[^\s#@/?&=]{2,60}$/u;

export function tagUrl(source: Source, handle: string): string {
  const h = encodeURIComponent(handle);
  return source === "tiktok" ? `https://www.tiktok.com/tag/${h}` : `https://www.instagram.com/explore/tags/${h}/`;
}

/** عناصر الأكتور ⇒ أكتر الهاشتاجات تكراراً (الأوزان بالتفاعل لو موجود). الهاشتاجات الصحية والبذور نفسها بتتشال. */
export function aggregate(items: readonly unknown[], source: Source, country: Country, now = new Date()): TrendingRow[] {
  const seeds = new Set(SEEDS[country].map((s) => s.toLowerCase()));
  const counts = new Map<string, number>();
  for (const it of items) {
    if (!it || typeof it !== "object") continue;
    const o = it as Record<string, unknown>;
    const engagement = Math.log10(10 + Math.max(0, Number(o.playCount ?? o.likesCount ?? o.diggCount ?? 0) || 0));
    const tags = Array.isArray(o.hashtags) ? o.hashtags : [];
    for (const t of new Set(tags.map(tagName))) {
      if (!VALID.test(t) || seeds.has(t) || categoryOfHealth(t)) continue;
      counts.set(t, (counts.get(t) ?? 0) + engagement);
    }
  }
  return [...counts.entries()]
    .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
    .slice(0, KEEP_PER_SOURCE)
    .map(([handle, score], i) => ({
      country, source, kind: "hashtag" as const, handle, name: handle, url: tagUrl(source, handle),
      category: categoryOf(handle) ?? "general", rank: i + 1, score: Math.round(score * 100) / 100,
      is_active: true as const, updated_at: now.toISOString(),
    }));
}

// كلمة صحية في الهاشتاج = مانخزنهاش خالص (categoryOf بترجّع null للصحي، فبنفرّق بينه وبين «من غير فئة» بفحص تاني).
const HEALTH_TAG = /دوا|دواء|علاج|صيدلي|انسولين|إنسولين|ضغط|مرض|medic|pharma|insulin/i;
function categoryOfHealth(t: string): boolean {
  return HEALTH_TAG.test(t);
}
