// chatShop.ts — «عايز أشتري كذا» (بند ٥٢): لينك الشرا المربوط بعمولة المالك الأول، وإلا بحث المتاجر المحلية، ومعاه
// أي سعر معروف بمصدره. كله نقي. لينكات أمازون بتتبني من amazonMarket.ts وبتعدّي على commissionLinks.ts في الرد.

import { productUrl, searchUrl, marketFor } from "../_shared/amazonMarket.ts";
import { type CatalogRow, matchCatalog } from "../_shared/amazonNeeds.ts";
import { commissionAmazonUrl, type Env, ownerTag } from "../_shared/commissionLinks.ts";
import { localStoreSearch } from "../_shared/localStores.ts";

export interface ShopOption {
  store: string;
  title: string;
  url: string;
  /** لينك بعمولة المالك. */
  affiliate: boolean;
}

/** سعر من بحث النت بمصدره (zad_web_prices). */
export interface WebPriceRow {
  name: string;
  store: string | null;
  price_low: number | string;
  price_high: number | string;
  currency: string;
  sources: Array<{ url?: string | null }> | null;
}

/**
 * لينكات شرا [item] في [country]: بلد ليه تاج ⇒ منتج الكتالوج المتحقق منه، وإلا بحث أمازون بالتاج. من غير تاج ⇒
 * المتاجر المحلية (تركيا بس حالياً) من غير أي عمولة. محل تاني اتطلب = مفيش. من غير صنف = مفيش.
 */
export function shopOptions(
  country: string, store: string, item: string, catalog: readonly CatalogRow[], env: Env,
): ShopOption[] {
  const term = item.trim();
  const wantStore = store.trim();
  if (!term || (wantStore && !/amazon|امازون|أمازون|trendyol|ترنديول/i.test(wantStore))) return [];
  if (!ownerTag(country, env)) {
    return localStoreSearch(country, term).map((l) => ({ store: l.store, title: term, url: l.url, affiliate: false }));
  }
  const market = marketFor(country, env);
  const product = matchCatalog({ name: term, reason: "", score: 0, days_left: null }, [...catalog]) as
    | (CatalogRow & { asin_verified: boolean | null }) | null;
  const verified = product?.asin && product.asin_verified ? product : null;
  const url = commissionAmazonUrl(verified ? productUrl(market, verified.asin!) : searchUrl(market, term), { country, env });
  return url ? [{ store: "Amazon", title: verified?.product_name_ar ?? term, url, affiliate: true }] : [];
}

/** سطر السعر المعروف من النت، أو null. */
export function webPriceLine(row: WebPriceRow | null): string | null {
  if (!row || !(Number(row.price_low) > 0)) return null;
  const low = Number(row.price_low);
  const high = Number(row.price_high);
  const range = high > low ? `${low}–${high}` : `${low}`;
  const source = row.sources?.find((s) => /^https:\/\//.test(String(s?.url ?? "")))?.url;
  if (!source) return null;
  return `- ${row.name}: ${range} ${row.currency}${row.store ? ` — ${row.store}` : ""} (بحث نت) — ${source}`;
}

/** صاحب الفيديو من لينك تيك توك، وإلا اسم الصفحة المتخزن. */
export function pickAuthor(url: string, store: string | null): string | null {
  return /tiktok\.com\/(@[\w.]+)\//.exec(url)?.[1] ?? (store?.trim() || null);
}

// «تحب أدوّرلك؟» (بند ٥٢) و«تحب أرشحلك خروجة؟» (بند ٢١): كل واحدة مرة في المحادثة، وبعد «لأ» تسكت (قرار ٧٫٥).
const ASK = "(تحب|تحبي|تبي|تبغي|تبغى|عايزني|عاوزني|تريدني)[^.!؟?\\n]{0,20}";
const OFFERS = [
  new RegExp(`${ASK}(أ|ا)دو[ّ]?ر[^.!؟?\\n]{0,40}[؟?]`, "u"),
  new RegExp(`${ASK}(أ|ا)(رشح|قترح)[^.!؟?\\n]{0,20}(خروج|فسح|مطعم|سينما|سفر|رحل)[^.!؟?\\n]{0,30}[؟?]`, "u"),
];

/** يشيل العرض من الرد لو اتعرض قبل كده في المحادثة. نقي. */
export function dropRepeatSearchOffer(reply: string, earlierReplies: string): string {
  let out = reply;
  for (const offer of OFFERS) {
    if (offer.test(earlierReplies)) out = out.replace(new RegExp(offer.source, "gu"), "");
  }
  if (out === reply) return reply;
  return out.replace(/[ \t]+$/gm, "").replace(/\n{3,}/g, "\n\n").trim() || reply;
}
