// بند ٥٢: متاجر مشهورة وصفحات رائجة لمصر والسعودية، مرتبة على ذوق العميل هو بس. نقي: من غير شبكة.
// المدخل: صفوف zad_popular_stores / zad_trending_pages (عامة)، وسمات العميل الشخصية من التوأم (zad_my_all_traits: بتاعته هو،
// مش أعضاء البيت، ودليل ≥ ٣) ونواقص بيته. الخرج ترتيب وتصفية بس، وعمره ما بيرجّع نص من سماته. من غير سمات ⇒ الترتيب العام
// للبلد. لينك الخروج بيعدّي على commissionUrl: أمازون بتاجنا، SHEIN بلينك لوحة معتمد من zad_affiliate_offers، والباقي زي ما هو.

import { commissionUrl, type Env, isSheinUrl } from "./commissionLinks.ts";

export type Category = "general" | "grocery" | "food" | "fashion_home" | "electronics" | "beauty";
export const CATEGORIES: readonly Category[] = ["general", "grocery", "food", "fashion_home", "electronics", "beauty"];

export const MIN_EVIDENCE = 3;

export interface PopularStoreRow {
  country: string;
  store_key: string;
  name: string;
  url: string;
  category: string;
  affiliate_network: string | null;
  rank: number;
}

export interface TrendingPageRow {
  country: string;
  source: string;
  kind: string;
  handle: string;
  name: string;
  url: string;
  category: string;
  rank: number;
  score: number | string | null;
}

export interface TwinTraitRow {
  trait?: string | null;
  key?: string | null;
  value?: unknown;
  evidence_count?: number | string | null;
}

export interface OfferLink {
  affiliate_url: string;
}

/** كلمة عامة (من اسم هاشتاج أو صنف أو محل) ⇒ فئة، أو null. العربي والإنجليزي. */
const WORDS: Array<[Exclude<Category, "general">, RegExp]> = [
  ["grocery", /بقال|سوبر|خضار|فاكه|لحم|فراخ|دجاج|لبن|حليب|جبن|زبد|خبز|عيش|ارز|أرز|سكر|زيت|مكرون|شاي|قهو|بيض|grocery|supermarket|carrefour|hyper|market/i],
  ["food", /مطعم|اكل|أكل|وجب|بيتزا|برجر|حلو|طلبات|وصف|طبخ|مطبخ|restaurant|food|talabat|recipe|pizza|burger|cook/i],
  ["fashion_home", /ملابس|لبس|فستان|حذاء|جزم|شنط|موضه|موضة|عبايه|عباية|مفارش|اثاث|أثاث|ديكور|بيت|منزل|fashion|shein|outfit|dress|home|decor|style/i],
  ["electronics", /موبايل|هاتف|جوال|لابتوب|سماع|شاشه|شاشة|الكترون|إلكترون|ايفون|سامسونج|tech|phone|iphone|laptop|gadget|electronic/i],
  ["beauty", /مكياج|عناية|بشره|بشرة|شعر|عطر|كريم|makeup|beauty|skincare|perfume|hair/i],
];

/** كلام صحي ماينفعش يدخل في تخصيص التسوق ولا يتخزّن في أي حتة. */
const HEALTH = /دوا|دواء|علاج|صيدلي|سكر[ ]?الدم|انسولين|إنسولين|ضغط|مرض|تحليل|روشت|medic|pharma|insulin|glucose/i;

export function categoryOf(text: string | null | undefined): Category | null {
  const t = String(text ?? "");
  if (!t || HEALTH.test(t)) return null;
  for (const [cat, re] of WORDS) if (re.test(t)) return cat;
  return null;
}

function strings(v: unknown, depth = 0): string[] {
  if (typeof v === "string") return [v];
  if (depth > 1 || v === null || typeof v !== "object") return [];
  return Object.values(v as Record<string, unknown>).flatMap((x) => strings(x, depth + 1));
}

/**
 * وزن كل فئة لعميل واحد من سماته الشخصية (دليل ≥ ٣، من غير staple) ونواقصه. فاضي = مفيش ذوق معروف.
 * [traits] لازم تكون جاية بـuser_id بتاعه وmember_id فاضي (zad_my_all_traits)؛ هنا بس نتجاهل أي صف ضعيف الدليل.
 */
export function tasteWeights(traits: readonly TwinTraitRow[], needed: readonly string[] = []): Map<Category, number> {
  const w = new Map<Category, number>();
  const add = (c: Category | null, n: number) => {
    if (c && n > 0) w.set(c, (w.get(c) ?? 0) + n);
  };
  for (const t of traits) {
    const ev = Number(t.evidence_count);
    if (!(ev >= MIN_EVIDENCE) || t.trait === "staple") continue;
    const text = [t.key ?? "", ...strings(t.value)].join(" ");
    add(categoryOf(text), Math.min(ev, 10) / 10);
  }
  for (const n of needed.slice(0, 20)) add(categoryOf(n) ?? "grocery", 0.5);
  return w;
}

const weight = (w: ReadonlyMap<Category, number>, c: string) => w.get(c as Category) ?? 0;

/** ترتيب المتاجر: الأعلى وزناً لذوقه الأول، وبعدها الترتيب العام. من غير ذوق ⇒ الترتيب العام بس. */
export function rankStores<T extends { category: string; rank: number }>(rows: readonly T[], w: ReadonlyMap<Category, number>): T[] {
  return [...rows].sort((a, b) => weight(w, b.category) - weight(w, a.category) || a.rank - b.rank);
}

/**
 * الصفحات الرائجة: لو عنده ذوق بنعرض فئاته (+ العامة) بس، وإلا لو ماطلعش حاجة بنرجع للعام. الأعلى وزناً ثم السكور.
 * [max] حد أقصى صغير.
 */
export function rankTrending<T extends { category: string; rank: number; score?: number | string | null }>(
  rows: readonly T[], w: ReadonlyMap<Category, number>, max = 5,
): T[] {
  const fits = w.size ? rows.filter((r) => weight(w, r.category) > 0 || r.category === "general") : [];
  const pool = fits.length ? fits : rows;
  return [...pool]
    .sort((a, b) => weight(w, b.category) - weight(w, a.category) || a.rank - b.rank || Number(b.score ?? 0) - Number(a.score ?? 0))
    .slice(0, max);
}

export interface PopularLink {
  store: string;
  url: string;
  affiliate: boolean;
}

/** لينكات الخروج: كله بعد commissionUrl. SHEIN = أول لينك لوحة معتمد (وإلا بيتشال). مابيرميش. */
export function popularStoreLinks(
  stores: readonly PopularStoreRow[], offers: readonly OfferLink[], country: string, env: Env, max = 4,
): PopularLink[] {
  const out: PopularLink[] = [];
  for (const s of stores) {
    if (out.length >= max) break;
    try {
      if (s.affiliate_network === "shein" || isSheinUrl(s.url)) {
        const offer = offers.find((o) => typeof o.affiliate_url === "string" && o.affiliate_url.trim())?.affiliate_url.trim();
        const url = offer ? commissionUrl(offer, { country, env, allowedShein: [offer] }) : null;
        if (url) out.push({ store: s.name, url, affiliate: true });
        continue;
      }
      const url = commissionUrl(s.url, { country, env });
      if (url) out.push({ store: s.name, url, affiliate: /amazon\./i.test(url) });
    } catch { /* صف مكسور: نعديه */ }
  }
  return out;
}
