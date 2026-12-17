// medicinePriceLookup.ts — سعر دوا من نتايج بحث حقيقية، بمصدره وتاريخه (طلب المالك ٢٠٢٦-١٢-٠٦).
//
// القواعد: مفيش سعر من غير نتيجة بحث فيها الرقم + عملة بلد العميل + اسم الدوا، ومعاها رابطها. مفيش متوسط ولا تخمين،
// ومفيش نداء موديل (الاستخراج بنمط نصي). البحث بنص المنتج بس: مفيش اسم عميل ولا مريض ولا روشتة كاملة (الروشتة
// بتتبعت سطر سطر). «سعر رسمي» لو الدومين في قايمة المصادر الرسمية للبلد، وغير كده «سعر المتجر». الرابط بيعدّي على
// commissionUrl (بوابة اللينكات). الكاش ٢٤ ساعة لكل بلد+منتج. نقي: البحث والكاش بيتحقنوا.

import { commissionUrl } from "../_shared/commissionLinks.ts";

export interface WebHit {
  title: string;
  url: string;
  snippet: string;
}

export interface PriceResult {
  store: string;
  price: number;
  currency: string;
  source_url: string;
  /** official = سعر رسمي، store = سعر المتجر. */
  label: "official" | "store";
  fetched_at: string;
}

export interface LookupDeps {
  search: (query: string) => Promise<WebHit[]>;
  cacheGet: (key: string, ttlMs: number) => Promise<{ results: PriceResult[] } | null>;
  cacheSet: (key: string, value: { results: PriceResult[] }) => Promise<void>;
  now: () => number;
}

export const LOOKUP_TTL_MS = 24 * 3600_000;
export const MAX_RESULTS = 5;

/** عملة البلد وكلماتها في النص. بلد مش هنا = مفيش بحث (مانخمنش عملة). */
const CURRENCY: Record<string, { code: string; words: string[]; ar: string }> = {
  EG: { code: "EGP", words: ["جنيه", "جنية", "ج.م", "ج م", "egp", "l.e", "le", "£"], ar: "مصر" },
  SA: { code: "SAR", words: ["ريال", "ر.س", "sar", "sr"], ar: "السعودية" },
  AE: { code: "AED", words: ["درهم", "د.إ", "aed"], ar: "الإمارات" },
  KW: { code: "KWD", words: ["دينار", "د.ك", "kwd", "kd"], ar: "الكويت" },
  QA: { code: "QAR", words: ["ريال", "ر.ق", "qar"], ar: "قطر" },
  BH: { code: "BHD", words: ["دينار", "د.ب", "bhd"], ar: "البحرين" },
  OM: { code: "OMR", words: ["ريال", "ر.ع", "omr"], ar: "عمان" },
  JO: { code: "JOD", words: ["دينار", "د.أ", "jod"], ar: "الأردن" },
  TR: { code: "TRY", words: ["tl", "try", "₺", "lira", "ليرة"], ar: "تركيا" },
};

/**
 * مصادر رسمية بالدومين. السعودية: sfda.gov.sa (الدومين اتأكد إنه شغال ٢٠٢٦-١٢-٠٦، مش إن فيه قايمة أسعار بعينها).
 * مصر: فاضية عن قصد، eda.mohp.gov.eg ماردّش من هنا فماتأكدش. أي دومين يتضاف بعد ما المالك يتأكد منه.
 */
export const OFFICIAL_HOSTS: Record<string, string[]> = {
  EG: [],
  SA: ["sfda.gov.sa"],
};

const AR_DIGITS = "٠١٢٣٤٥٦٧٨٩";
const plain = (s: string): string =>
  s.replace(/[٠-٩]/g, (d) => String(AR_DIGITS.indexOf(d))).replace(/٫/g, ".").replace(/٬/g, ",")
    .replace(/[ً-ٰٟ]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").toLowerCase();

const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

export function hostOf(url: string): string | null {
  try {
    const u = new URL(url);
    return u.protocol === "https:" ? u.hostname.replace(/^www\./, "").toLowerCase() : null;
  } catch {
    return null;
  }
}

export function isOfficial(country: string, url: string): boolean {
  const h = hostOf(url);
  return !!h && (OFFICIAL_HOSTS[country] ?? []).some((o) => h === o || h.endsWith(`.${o}`));
}

const DOSE_TOKEN = /^(\d+(?:\.\d+)?)([a-z\u0600-\u06FF]+)$/i;

/** الدوا بيظهر في النص: كل كلمات الاسم (٣ حروف+) وأرقام التركيز كأرقام كاملة (١ مش ١٠٠). */
export function mentions(text: string, name: string, strength: string | null): boolean {
  const t = plain(text);
  const rawTokens = plain(name).split(/[^\p{L}\p{N}]+/u).filter(Boolean);
  let words = rawTokens.filter((w) => w.length >= 3 || /^\d+$/.test(w));
  if (words.length === 0) words = rawTokens.filter((w) => w.length >= 2);
  if (words.length === 0) return false;
  const wordMatches = (w: string) => {
    if (t.includes(w)) return true;
    const dose = DOSE_TOKEN.exec(w);
    if (!dose) return false;
    return new RegExp(`(?<![\\d.,])${esc(dose[1])}\\s*${esc(dose[2])}(?![\\p{L}])`, "u").test(t);
  };
  if (!words.every(wordMatches)) return false;
  const nums = plain(strength ?? "").match(/\d+(?:\.\d+)?/g) ?? [];
  return nums.every((n) => new RegExp(`(?<![\\d.,])${esc(n)}(?!\\d|[.,]\\d)`).test(t));
}

function parsePriceNumber(raw: string): number {
  // Handle thousands separators like 1,250 or 1,250.50 vs comma decimal 99,50.
  const normalized = /^\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?$/.test(raw)
    ? raw.replace(/,/g, "")
    : raw.replace(",", ".");
  return Number(normalized);
}

/** أول سعر بعملة البلد في النص (رقم قبل أو بعد كلمة العملة)، أو null. */
export function priceIn(text: string, country: string): number | null {
  const cur = CURRENCY[country];
  if (!cur) return null;
  const t = plain(text);
  const words = cur.words.map((w) => {
    const pw = plain(w);
    return pw.includes(".") ? `${esc(pw)}\\.?` : esc(pw);
  }).join("|");
  const num = "(?<![\\d.,])(\\d{1,3}(?:,\\d{3})+(?:\\.\\d{1,2})?|\\d{1,5}(?:[.,]\\d{1,2})?)(?![\\d.,])";
  const re = new RegExp(`${num}\\s*(?:${words})(?![\\p{L}])|(?<![\\p{L}])(?:${words})\\s*${num}`, "gu");
  for (const m of t.matchAll(re)) {
    const v = parsePriceNumber(m[1] ?? m[2]);
    if (Number.isFinite(v) && v > 0 && v < 100_000) return v;
  }
  return null;
}

/** نتايج البحث ⇒ أسعار بمصادرها. بيتشال: من غير https، رابط ماعدّاش البوابة، دومين مكرر، من غير اسم دوا أو سعر. */
export function pricesFromHits(
  hits: WebHit[], country: string, name: string, strength: string | null, fetchedAt: string,
): PriceResult[] {
  const cur = CURRENCY[country];
  if (!cur) return [];
  const seen = new Set<string>();
  const out: PriceResult[] = [];
  for (const h of hits) {
    const host = hostOf(h.url);
    if (!host || seen.has(host)) continue;
    const text = `${h.title} ${h.snippet}`;
    if (!mentions(text, name, strength)) continue;
    const price = priceIn(text, country);
    if (price === null) continue;
    const link = commissionUrl(h.url, { country });
    if (!link || !link.startsWith("https://")) continue;
    seen.add(host);
    out.push({
      store: host, price, currency: cur.code, source_url: link,
      label: isOfficial(country, h.url) ? "official" : "store", fetched_at: fetchedAt,
    });
  }
  // الرسمي الأول، وبعدها الأرخص. مفيش حساب على الأرقام.
  out.sort((a, b) => (a.label === b.label ? a.price - b.price : a.label === "official" ? -1 : 1));
  return out.slice(0, MAX_RESULTS);
}

const keyText = (name: string, strength: string | null, form: string | null) =>
  plain([name, strength, form].filter(Boolean).join(" ")).replace(/\s+/g, " ").trim().slice(0, 100);

export type LookupAnswer =
  | { ok: true; results: PriceResult[]; from: "cache" | "search" }
  | { ok: false; reason: "bad_input" | "country_unsupported" };

/** البحث بنص المنتج + اسم البلد بس. من غير نتيجة = results فاضية («مفيش سعر متاح»). */
export async function medicinePriceLookup(
  deps: LookupDeps,
  input: { name: unknown; strength?: unknown; form?: unknown; country: string | null },
): Promise<LookupAnswer> {
  const str = (v: unknown, n: number) => (typeof v === "string" ? v.replace(/\s+/g, " ").trim().slice(0, n) : "");
  const name = str(input.name, 80);
  const strength = str(input.strength, 40) || null;
  const form = str(input.form, 40) || null;
  const country = String(input.country ?? "").trim().toUpperCase();
  if (name.length < 2) return { ok: false, reason: "bad_input" };
  if (!CURRENCY[country]) return { ok: false, reason: "country_unsupported" };
  const key = `med_price_lookup:${country}:${keyText(name, strength, form)}`;
  const cached = await deps.cacheGet(key, LOOKUP_TTL_MS);
  if (cached && Array.isArray(cached.results)) return { ok: true, results: cached.results, from: "cache" };
  const query = [name, strength, form, "سعر", CURRENCY[country].ar].filter(Boolean).join(" ");
  let searchFailed = false;
  const hits = await deps.search(query).catch(() => {
    searchFailed = true;
    return [] as WebHit[];
  });
  const results = pricesFromHits(hits, country, name, strength, new Date(deps.now()).toISOString());
  if (!searchFailed) await deps.cacheSet(key, { results });
  return { ok: true, results, from: "search" };
}
