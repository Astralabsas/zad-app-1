// مفيش لينك أمازون أو SHEIN يوصل للعميل من غير عمولة المالك (F1، ٢٠٢٦-١٢-٠١).
//
// أمازون: متجر ليه تاج عندنا (مصر، السعودية، أو AMAZON_ASSOCIATE_TAG_<CC>) ⇒ نفس اللينك بتاجنا (بدل أي تاج تاني).
// متجر من غير تاج أو لينك مختصر (amzn.to) ⇒ بحث بتاجنا في متجر سوق العميل (marketFor).
// الاستثناء: amazon.com.tr لعميل تركيا (مفيش تاج) ⇒ اللينك نفسه من غير تاج.
// SHEIN: لينك بيعدّي بس لو هو بالحرف لينك جه من قاعدة البيانات في نفس اللفة (`allowedShein`). مفيش باراميتر بيتركّب.
// كله نقي: مفيش شبكة.

import { amazonDelivers, marketFor, searchUrl } from "./amazonMarket.ts";

export type Env = (name: string) => string | undefined;
const denoEnv: Env = (n) => Deno.env.get(n);

export interface CommerceOptions {
  /** بلد العميل؛ من غيره سوق السعودية (الافتراضي بتاع marketFor). */
  country?: string | null;
  env?: Env;
  /** كلمة البحث لو اللينك نفسه مافيهوش (اسم الصنف). */
  term?: string | null;
  /** لينكات SHEIN اللي جت من قاعدة البيانات في اللفة دي. */
  allowedShein?: Iterable<string>;
}

/** الأسامي القديمة ZAD_AMAZON_EG_TAG / ZAD_AMAZON_SA_TAG بتفضل شغالة (dealLink.ts). */
function withLegacy(env: Env): Env {
  return (name) => {
    const v = env(name)?.trim();
    if (v) return v;
    const m = /^AMAZON_ASSOCIATE_TAG_(EG|SA)$/.exec(name);
    return m ? env(`ZAD_AMAZON_${m[1]}_TAG`)?.trim() || undefined : undefined;
  };
}

/** تاج المالك لمتجر بلد [cc]، أو null. */
export function ownerTag(cc: string, env: Env = denoEnv): string | null {
  const e = withLegacy(env);
  if (cc === "EG" || cc === "SA") return marketFor(cc, e).tag;
  return e(`AMAZON_ASSOCIATE_TAG_${cc}`) ?? null;
}

const AMAZON_HOST = /(?:^|\.)amazon\.((?:com?\.)?[a-z]{2,3})$/;
const AMAZON_SHORT = /^(?:www\.)?(?:a\.co|amzn\.[a-z]{2,4})$/;

/** بلد متجر أمازون من الهوست، أو null لو مش متجر أمازون. */
export function amazonStoreCountry(host: string): string | null {
  const tld = AMAZON_HOST.exec(host.toLowerCase())?.[1];
  if (!tld) return null;
  if (tld === "com") return "US";
  if (tld === "co.uk") return "GB";
  return tld.slice(-2).toUpperCase();
}

function parse(raw: string): URL | null {
  const t = raw.trim();
  try {
    return new URL(/^[a-z][a-z0-9+.-]*:/i.test(t) ? t : `https://${t}`);
  } catch {
    return null;
  }
}

/** لينك SHEIN: هوست فيه shein، أو لينك وسيط شايل صفحة shein.com جواه. */
export function isSheinUrl(raw: string): boolean {
  const url = parse(raw);
  if (!url) return false;
  if (url.hostname.split(".").some((label) => label.includes("shein"))) return true;
  let rest = url.pathname + url.search;
  try {
    rest = decodeURIComponent(rest);
  } catch { /* ترميز مكسور: نفحصه زي ما هو */ }
  return /(?:\/\/|\.)shein\.com/i.test(rest);
}

export function isAmazonUrl(raw: string): boolean {
  const host = parse(raw)?.hostname ?? "";
  return amazonStoreCountry(host) !== null || AMAZON_SHORT.test(host);
}

/** لينك أمازون بعمولة المالك: بتاجنا، أو بحث في متجر سوق العميل. null = مش لينك أمازون. */
export function commissionAmazonUrl(raw: string, opts: CommerceOptions = {}): string | null {
  const url = parse(raw);
  if (!url || (url.protocol !== "https:" && url.protocol !== "http:")) return null;
  const cc = amazonStoreCountry(url.hostname);
  if (cc === null && !AMAZON_SHORT.test(url.hostname)) return null;
  const env = opts.env ?? denoEnv;
  const customer = String(opts.country ?? "").toUpperCase();
  const local = cc !== null && cc === customer;
  const delivers = amazonDelivers(opts.country, withLegacy(env));
  const market = marketFor(opts.country, withLegacy(env));
  // كلمة بحث الموديل خربتها (U+FFFD أو % زايدة): بنشيل الكلمات البايظة، ولو مفيش غير المصطلح اللي العميل طلبه.
  const dirtyK = url.searchParams.get("k");
  if (dirtyK && /[\uFFFD%]/.test(dirtyK)) {
    const clean = dirtyK.split(" ").filter((w) => w && !/[\uFFFD%]/.test(w)).join(" ") || opts.term?.trim() || "";
    if (clean) url.searchParams.set("k", clean);
    else {
      url.searchParams.delete("k");
      if (delivers) return `https://${market.domain}/deals?tag=${encodeURIComponent(market.tag ?? "")}`;
    }
  }
  // متجر بلد العميل بتاجنا لو عندنا تاج ليه، حتى من غير AMAZON_DOMAIN_<CC>.
  const tag = cc && (delivers || local) && !url.username && !url.password && !url.port ? ownerTag(cc, env) : null;
  if (tag) {
    url.protocol = "https:";
    url.searchParams.set("tag", tag);
    return url.toString();
  }
  if (!delivers) {
    // بلد من غير متجر بيوصّله ولا تاج (تركيا، الكويت…): متجره المحلي بيفضل زي ما هو من غير تاج، وأي متجر تاني
    // (amazon.sa خصوصاً، مابيوصّلش) مايتبعتش له (المالك ٤/١٢).
    if (!local) return null;
    url.protocol = "https:";
    url.searchParams.delete("tag");
    return url.toString();
  }
  const asin = /\/(?:dp|gp\/product)\/([A-Z0-9]{10})(?:[/?]|$)/.exec(url.pathname)?.[1];
  const term = (cc ? url.searchParams.get("k")?.trim() : "") || opts.term?.trim() || asin;
  return term ? searchUrl(market, term) : `https://${market.domain}/deals?tag=${encodeURIComponent(market.tag ?? "")}`;
}

let warnedNoSheinCommission = false;
/** SHEIN_ONELINK_BASE لسه مااتحطش (خطوة المالك): لينك SHEIN مش معتمد بيتشال، وبنقول مرة واحدة في العملية. */
function warnNoSheinCommission(env: Env): void {
  if (warnedNoSheinCommission || env("SHEIN_ONELINK_BASE")?.trim()) return;
  warnedNoSheinCommission = true;
  console.warn("shein_no_commission");
}

/** لينك جاي من بيانات (مش من موديل ولا من قايمة SHEIN المعتمدة): أمازون بعمولتنا، SHEIN مايتبعتش، غيرهم زي ما هو. */
export function commissionUrl(raw: string, opts: CommerceOptions = {}): string | null {
  if (isSheinUrl(raw)) {
    if (new Set(opts.allowedShein ?? []).has(raw.trim())) return raw.trim();
    warnNoSheinCommission(opts.env ?? denoEnv);
    return null;
  }
  return isAmazonUrl(raw) ? commissionAmazonUrl(raw, opts) : raw;
}

/**
 * لينك من شبكة أفلييت (DCM): تحويل تتبع من طرف تالت مابيتلمسش (النسبة جواه، حتى لو شايل صفحة المتجر)،
 * واللي هوسته أمازون أو SHEIN مباشرة بيعدّي على commissionUrl.
 */
export function commissionTrackedUrl(raw: string, opts: CommerceOptions = {}): string | null {
  const labels = (parse(raw)?.hostname ?? "").split(".");
  return isAmazonUrl(raw) || labels.some((l) => l.includes("shein")) ? commissionUrl(raw, opts) : raw;
}

// ── SHEIN: لينك المنتج نفسه (تجربة، مقفول) ──────────────────────────────────────────────────────────────
// الافتراضي والمضمون: لينك لوحة SHEIN الشغال (onelink فيه koc_id) من zad_affiliate_offers. ده تجربة بس: صفحة المنتج +
// `ad_type=KOC&campaign=goods&koc_id=<SHEIN_AFFILIATE_ID>` (نفس الباراميترات اللي صفحة اللوحة بتوصّل ليها). **مش مثبت** إن SHEIN
// بتنسب العمولة على صفحة منتج عادية: ده بيتثبت بشرا تجريبي بيظهر في لوحة SHEIN، وقبلها `ZAD_SHEIN_PRODUCT_PARAMS` مقفول.

/** لينك لوحة SHEIN بالشكل اللي اللوحة بتطلّعه. الشكل بس: المعتمد هو اللي جه من zad_affiliate_offers. */
export const SHEIN_ONELINK = /^https:\/\/onelink\.shein\.com\/\d+\/[A-Za-z0-9]+\/?(\?\S*)?$/;

const SHEIN_PRODUCT_PATH = /-p-\d+(?:-cat-\d+)?\.html$/;
const KOC_ID = /^\d{4,20}$/;

/** صفحة منتج SHEIN نضيفة: https، هوست shein.com أو فرعه، من غير بيانات دخول ولا بورت ولا باراميترات. للصورة والعنوان بس. */
export function sheinProductPage(raw: unknown): string | null {
  if (typeof raw !== "string" || raw.length > 500) return null;
  const url = parse(raw);
  if (!url || url.protocol !== "https:" || url.username || url.password || url.port) return null;
  const host = url.hostname.toLowerCase();
  if (!(host === "shein.com" || host.endsWith(".shein.com")) || !SHEIN_PRODUCT_PATH.test(url.pathname)) return null;
  return `https://${host}${url.pathname}`;
}

/** مفتاح فكرة من كلمة العميل في zad_shein_member_picks (العمود لازم رابط SHEIN ومايتكررش). مش لينك للعميل. */
export function sheinIdeaKey(term: string): string {
  return `https://ar.shein.com/pdsearch/${encodeURIComponent(term).slice(0, 400)}/`;
}

/** تجربة لينك المنتج شغالة؟ `ZAD_SHEIN_PRODUCT_PARAMS` = 1 أو true. الافتراضي مقفول. */
export function sheinProductParamsOn(env: Env = denoEnv): boolean {
  return ["1", "true"].includes((env("ZAD_SHEIN_PRODUCT_PARAMS") ?? "").trim().toLowerCase());
}

/** صفحة المنتج + باراميترات المالك، لو التجربة شغالة والـid متظبط؛ غير كده null (والمنتج بيروح للينك اللوحة). */
export function sheinProductCommissionUrl(page: unknown, env: Env = denoEnv): string | null {
  if (!sheinProductParamsOn(env)) return null;
  const koc = (env("SHEIN_AFFILIATE_ID") ?? "").trim();
  const clean = sheinProductPage(page);
  if (!KOC_ID.test(koc) || !clean) return null;
  return `${clean}?ad_type=KOC&campaign=goods&koc_id=${koc}`;
}

/** لينك منتج بباراميترات المالك بالشكل ده بالظبط: https، هوست SHEIN، صفحة منتج، التلات باراميترات مرة واحدة وولا حاجة غيرهم. */
export function isSheinProductCommissionUrl(raw: unknown): boolean {
  if (typeof raw !== "string" || raw.length > 600 || /\s/.test(raw)) return false;
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return false;
  }
  if (url.username || url.password || url.port || url.hash || !sheinProductPage(`${url.origin}${url.pathname}`)) return false;
  const keys = [...url.searchParams.keys()];
  const only = (k: string) => url.searchParams.getAll(k).length === 1 ? url.searchParams.get(k) : null;
  return keys.length === 3 && only("ad_type") === "KOC" && only("campaign") === "goods" && KOC_ID.test(only("koc_id") ?? "");
}

/** لينك أمازون https لمتجر عليه تاج المالك لنفس المتجر. */
export function isOwnerAmazonUrl(raw: string, env: Env = denoEnv): boolean {
  if (!raw.startsWith("https://")) return false;
  const url = parse(raw);
  if (!url || url.username || url.password || url.port) return false;
  const cc = amazonStoreCountry(url.hostname);
  const tag = cc ? ownerTag(cc, env) : null;
  return tag !== null && url.searchParams.get("tag") === tag;
}

/** ينفع يتحط زرار؟ SHEIN لأ (ليه طريقه)، أمازون بتاج المالك بس، وغيرهم آه. */
export function isButtonSafeUrl(raw: string, env: Env = denoEnv): boolean {
  if (isSheinUrl(raw)) return false;
  return !isAmazonUrl(raw) || isOwnerAmazonUrl(raw, env);
}

// لينك بمخطط، أو دومين أمازون/SHEIN مكتوب من غيره (تليجرام بيحوّله لينك لوحده)، ومعاه «:» أو «—» اللي قبله.
const TOKEN =
  /([ \t]*[:—][ \t]*|[ \t]+)?(https?:\/\/[^\s)\]»"'<>]+|(?<![\w.\/@=%-])(?:[a-z0-9-]+\.)*(?:amazon\.(?:com?\.)?[a-z]{2,3}|amzn\.(?:to|eu|asia|in)|a\.co|[a-z0-9-]*shein[a-z0-9-]*\.(?:com?\.)?[a-z]{2,3})(?![\w-]|\.\w)(?:[\/?][^\s)\]»"'<>]*)?)/gi;
const TRAILING = /[.,،؛!؟?:*]+$/u;

function mapLinks(text: string, map: (url: string, line: string) => string | null): string {
  return text.split("\n").map((line) =>
    line.replace(TOKEN, (whole: string, lead: string | undefined, token: string) => {
      const url = token.replace(TRAILING, "");
      const tail = token.slice(url.length);
      const next = map(url, line);
      if (next === url) return whole;
      return next === null ? tail : `${lead ?? ""}${next}${tail}`;
    })
  ).join("\n");
}

const isBare = (url: string) => !/^https?:\/\//i.test(url) && !/[\/?]/.test(url);
const onSheinLine = (line: string) => /—\s*SHEIN/i.test(line);

/** يشيل أي لينك SHEIN مش من القايمة المعتمدة (ومنها لينك وسيط مكتوب على سطر «— SHEIN»). */
export function stripUnapprovedShein(text: string, allowed: Iterable<string> = [], env: Env = denoEnv): string {
  const ok = new Set(allowed);
  return mapLinks(text, (url, line) => {
    if (ok.has(url)) return url;
    if (isSheinUrl(url)) {
      if (!isBare(url)) warnNoSheinCommission(env);
      return isBare(url) ? "SHEIN" : null;
    }
    return onSheinLine(line) && !isAmazonUrl(url) ? null : url;
  });
}

/** نص رايح للعميل: أمازون بعمولتنا، وSHEIN المعتمد بس. دومين مكتوب لوحده بيبقى اسم من غير لينك. */
export function sanitizeCommerceText(text: string, opts: CommerceOptions = {}): string {
  return mapLinks(stripUnapprovedShein(text, opts.allowedShein, opts.env ?? denoEnv), (url) => {
    if (isSheinUrl(url) || !isAmazonUrl(url)) return url;
    return isBare(url) ? "Amazon" : commissionAmazonUrl(url, opts);
  });
}
