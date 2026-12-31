// رابط العرض (طلب المالك ١٠/١١): عرض الصبح كان بيتبعت باسم المنتج والمحل من غير رابط لما مصدره بحث حي
// (نون، كارفور، النهدي…). القواعد بالترتيب:
// ١. رابط أفلييت (أمازون بالتاج) بيتبعت بس لو ردّ 200 ساعتها.
// ٢. من غيره: رابط بحث جوه موقع المحل باسم المنتج كامل — بس للمحلات اللي قالبها ردّ 200 (المقاس ١٠/١١:
//    نون والدواء ولولو 403، بنده 404، فمش هنا) — وبرضه بيتفحص ساعتها.
// ٣. مفيش رابط مضمون ⇒ الرسالة زي ما هي، نص بس.

import { marketFor } from "../_shared/amazonMarket.ts";
import { commissionAmazonUrl, commissionUrl, isAmazonUrl, isSheinUrl, sanitizeCommerceText } from "../_shared/commissionLinks.ts";
import { dropLink, videosForChat } from "./videoLinks.ts";

/**
 * تاج أمازون لسوق البلد (مصر amazon.eg، السعودية amazon.sa). نفس أسرار المشروع اللي
 * ترشيحات الرئيسية ولينك النواقص بيقروها (`_shared/amazonMarket.ts`):
 * AMAZON_ASSOCIATE_TAG_EG / AMAZON_ASSOCIATE_TAG_SA. الأسامي القديمة ZAD_AMAZON_EG_TAG /
 * ZAD_AMAZON_SA_TAG بتفضل شغالة لو حد كان حاططها، وإلا التاج الافتراضي.
 */
export function amazonTag(country: string, env: (k: string) => string | undefined = (k) => Deno.env.get(k)): string | null {
  if (country !== "EG" && country !== "SA") return null;
  const legacy = env(`ZAD_AMAZON_${country}_TAG`)?.trim() || undefined;
  return marketFor(country, (k) => env(k)?.trim() || (k === `AMAZON_ASSOCIATE_TAG_${country}` ? legacy : undefined)).tag;
}

const AMAZON_STORE = /amazon|أمازون|امازون/i;

/** رقم المنتج في أمازون من رابطه، أو null. */
export function asinOf(url: unknown): string | null {
  if (typeof url !== "string" || !/^https:\/\/(www\.)?amazon\.(eg|sa)\//.test(url.trim())) return null;
  return /\/(?:dp|gp\/product)\/([A-Z0-9]{10})(?:[/?]|$)/.exec(url.trim())?.[1] ?? null;
}

/** قوالب البحث اللي ردّت 200 في المقاس (١٠/١١). */
const STORE_SEARCH: Array<{ store: RegExp; country: string; url: (q: string) => string }> = [
  { store: /كارفور|carrefour/i, country: "EG", url: (q) => `https://www.carrefouregypt.com/mafegy/ar/search?keyword=${q}` },
  { store: /كارفور|carrefour/i, country: "SA", url: (q) => `https://www.carrefourksa.com/mafsau/ar/search?keyword=${q}` },
  { store: /النهدي|نهدي|nahdi/i, country: "SA", url: (q) => `https://www.nahdionline.com/ar-sa/search?query=${q}` },
  { store: /سبينيس|سبينس|spinneys/i, country: "EG", url: (q) => `https://www.spinneys-egypt.com/ar/search?q=${q}` },
  { store: /الدانوب|دانوب|danube/i, country: "SA", url: (q) => `https://www.danube.sa/ar/search?q=${q}` },
  { store: /سعودي|seoudi/i, country: "EG", url: (q) => `https://seoudisupermarket.com/ar/catalogsearch/result/?q=${q}` },
];

export interface DealLink {
  kind: "amazon" | "store_search";
  url: string;
}

/** الرابط المرشّح قبل الفحص، أو null. [item] = اسم المنتج كامل. */
export function candidateLink(
  deal: { item: string; store: string; product_url?: string | null },
  country: string,
  env?: (k: string) => string | undefined,
): DealLink | null {
  const item = deal.item.trim();
  if (item.length < 2) return null;
  const q = encodeURIComponent(item);
  if (AMAZON_STORE.test(deal.store) || asinOf(deal.product_url)) {
    const tag = amazonTag(country, env);
    const host = country === "EG" || country === "SA" ? marketFor(country, () => undefined).domain : null;
    if (!tag || !host) return null;
    const asin = asinOf(deal.product_url);
    // الرابط بيتبني من الباب الوحيد (commissionLinks.ts): التاج بتاعنا بيتحط هناك مش هنا.
    const url = commissionAmazonUrl(asin ? `https://${host}/dp/${asin}` : `https://${host}/s?k=${q}`, { country, env });
    return url ? { kind: "amazon", url } : null;
  }
  const search = STORE_SEARCH.find((s) => s.country === country && s.store.test(deal.store));
  return search ? { kind: "store_search", url: search.url(q) } : null;
}

/** بحث أمازون باسم منتج: الصفحة موجودة دايماً، وأمازون بيرد 503 على السيرفرات، فالفحص كان بيشيل لينك شغال. */
const amazonSearch = (raw: string): boolean => {
  const url = URL.parse(raw);
  return !!url && isAmazonUrl(raw) && url.pathname === "/s" && !!url.searchParams.get("k")?.trim();
};

// JavaScript's \b does not see Arabic letters.
const ASKS_LINK = /(?:^|\s)(?:ال)?(?:لينك|لنك|رابط|link)(?=\s|$)/i;
const LINK_FILLER =
  /^(?:(?:ال)?(?:لينك|لنك|رابط|link)|[وب]?(?:امازون|أمازون|amazon)|عايز[هة]?|عاوز[هة]?|ابغى|أبغى|ابي|أبي|ممكن|لو|سمحت[ي]?|ها?ت(?:ي)?(?:لي)?|جيب(?:ي)?(?:لي)?|ابعت(?:ي)?(?:لي)?|ارسل(?:ي)?(?:لي)?|من|على|علي|عن|في|بتاع|مصر|السعودية|يا|زاد|please|send|me|an?|the|for|from|on)$/i;
/** «هاتيلي لينك من أمازون لخلاط كهربا» ⇐ «خلاط كهربا»، أو null. سؤال قصير بس: الرسالة الطويلة للموديل. */
export function amazonLinkAsked(said: string): string | null {
  const text = said.replace(/[؟?!.,،]/g, " ").trim();
  if (!ASKS_LINK.test(text) || !AMAZON_STORE.test(text) || /https?:/.test(text) || text.split(/\s+/).length > 12) return null;
  const words = text.split(/\s+/).filter((w) => !LINK_FILLER.test(w));
  // «لخلاط»: the «for» goes; «لابتوب» and «لبن» keep their own letter.
  if (words[0]) words[0] = words[0].replace(/^لل(?=\S{3})/, "").replace(/^ل(?!اب|بن|مب|عب|حم|يف|وح|بس|وز)(?=\S{3})/, "");
  const item = words.join(" ");
  return item.length >= 2 ? item.slice(0, 80) : null;
}

/** 200 بعد التحويلات وإلا مفيش. فشل أو مهلة = مش مضمون. */
export async function answers200(url: string, fetcher: typeof fetch = fetch, timeoutMs = 5000): Promise<boolean> {
  try {
    const res = await fetcher(url, {
      method: "GET",
      redirect: "follow",
      signal: AbortSignal.timeout(timeoutMs),
      headers: { "user-agent": "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124 Mobile Safari/537.36" },
    });
    await res.body?.cancel();
    return res.status === 200;
  } catch {
    return false;
  }
}

/**
 * العرض برابط: مصدره المتخزّن لو https، وإلا رابط أمازون أو بحث المحل لو ردّ 200، وإلا زي ما هو.
 * الرابط بيمشي في `source` — نفس الحقل اللي زرار تيليجرام ولمسة الإشعار بيقروه (٤.٢٠، ٤.٢٢).
 */
export async function withDealLink<T extends { item: string; store: string; product_url?: string | null; source?: { kind: string; url: string | null; until: string | null } | null }>(
  deal: T | null,
  country: string,
  deps: { fetcher?: typeof fetch; env?: (k: string) => string | undefined } = {},
): Promise<T | null> {
  if (!deal) return deal;
  const own = deal.source?.url;
  if (deal.source && typeof own === "string" && /^https:\/\/\S{4,500}$/.test(own)) {
    // لينك المصدر بيعدّي على العمولة: أمازون بتاجنا، وSHEIN من غير لينك أفلييت مايتبعتش (commissionLinks.ts).
    const safe = commissionUrl(own, { country, env: deps.env, term: deal.item });
    if (safe === own) return deal;
    if (safe) return { ...deal, source: { ...deal.source, url: safe } };
    deal = { ...deal, source: { ...deal.source, url: null } };
  }
  const link = candidateLink(deal, country, deps.env);
  if (!link || !(amazonSearch(link.url) || await answers200(link.url, deps.fetcher))) return deal;
  return { ...deal, source: { kind: link.kind, url: link.url, until: deal.source?.until ?? null } };
}

// ── روابط أمازون في رد الشات (بلاغ المالك ١٠/١١) ────────────────────────────────────────────────
// الموديل كتب «[أمازون ناو](https://www.amazon.eg/gp/browse.html?node=…)»: من غير تاج، فمفيش عمولة، وتيليجرام
// والتطبيق مابيقروش Markdown فطلع خام ومقلوب. هنا: الرابط بيتكتب نضيف «النص: الرابط» عشان الموبايل يفتحه
// (تطبيق أمازون بيلقطه)، ورابط أمازون مصر/السعودية بياخد التاج، وبيتبعت بس لو ردّ 200 — وإلا النص لوحده.

const MD_LINK = /\[([^\]\n]{1,80})\]\((https?:\/\/[^\s)]+)\)/g;
const HTTPS_URL = /https:\/\/[^\s)\]»"'<>]+/g;
// المسار اختياري: «https://www.amazon.eg» لوحده اتبعت من غير تاج (بلاغ المالك ١٠/١١، بعد #٤٥٧).
/** رابط أمازون بالتاج بتاعنا (بدل أي تاج تاني)، أو null لو مش أمازون مصر/السعودية. */
export function withAmazonTag(raw: string, env?: (k: string) => string | undefined): string | null {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return null;
  }
  const country = /(^|\.)amazon\.eg$/.test(url.hostname) ? "EG" : /(^|\.)amazon\.sa$/.test(url.hostname) ? "SA" : null;
  const tag = country ? amazonTag(country, env) : null;
  if (!tag || url.protocol !== "https:" && url.protocol !== "http:") return null;
  url.protocol = "https:";
  url.searchParams.set("tag", tag);
  return url.toString();
}

export const NO_SURE_LINK = "ماكتبتش لينكات عشان مش متأكد منها. دوّر عليها بالاسم أضمن.";

/** A link the model wrote from its own head is not sent. */
export function withoutInventedLinks(reply: string, evidence: string): string {
  const known = evidence.toLowerCase();
  const bare = (u: string) => u.replace(/[.,،؛!؟?:*_]+$/u, "").replace(/\/+$/, "");
  let text = reply.replace(MD_LINK, (_m, label: string, url: string) => `${label.trim()}: ${url}`);
  // Amazon, SHEIN and videos have their own check in linksForChat.
  const invented = [...new Set((text.match(/https?:\/\/[^\s)\]»"'<>]+/g) ?? []).map(bare))]
    .filter((u) => !isAmazonUrl(u) && !isSheinUrl(u) && !/(youtube|youtu|tiktok|instagram)\./i.test(u) && !known.includes(u.toLowerCase()));
  if (!invented.length) return reply;
  for (const url of invented.sort((a, b) => b.length - a.length)) text = dropLink(text, url);
  return `${text.trimEnd()}\n\n${NO_SURE_LINK}`;
}

/**
 * الرد زي ما هيتبعت: روابط Markdown نضيفة، أمازون بعمولتنا (تاجنا أو بحث في متجر سوق العميل) ومفحوصة، وSHEIN
 * اللي جه من قاعدة البيانات في اللفة دي بس (commissionLinks.ts).
 */
export async function linksForChat(
  reply: string,
  deps: {
    fetcher?: typeof fetch;
    env?: (k: string) => string | undefined;
    isKnownLink?: (url: string) => Promise<boolean>;
    country?: string | null;
    allowedShein?: Iterable<string>;
    said?: string;
  } = {},
): Promise<string> {
  let text = reply.replace(MD_LINK, (_m, label: string, url: string) => `${label.trim()}: ${url}`);
  // فيديوهات يوتيوب وتيك توك مفحوصة قبل ما تتبعت (videoLinks.ts، بلاغ المالك ١٠/١١).
  text = await videosForChat(text, { fetcher: deps.fetcher, env: deps.env, isKnownLink: deps.isKnownLink });
  text = sanitizeCommerceText(text, { country: deps.country, env: deps.env, allowedShein: deps.allowedShein });
  const found = [...new Set((text.match(HTTPS_URL) ?? []).map((u) => u.replace(/[.,،؛!؟?:*]+$/u, "")))]
    .filter((u) => isAmazonUrl(u));
  // الأطول الأول، عشان لينك قصير مايتشالش من جوه لينك أطول.
  for (const url of found.sort((a, b) => b.length - a.length)) {
    if (!amazonSearch(url) && !(await answers200(url, deps.fetcher))) text = dropLink(text, url);
  }
  // العميل طلب لينك أمازون بالاسم والرد من غيره: البحث باسم المنتج بدل «مقدرش أجيب لينك».
  const item = amazonLinkAsked(deps.said ?? "");
  const link = item && !(text.match(HTTPS_URL) ?? []).some(isAmazonUrl) ? candidateLink({ item, store: "amazon" }, String(deps.country ?? ""), deps.env) : null;
  if (link) return `«${item}» على أمازون:\n${link.url}`;
  // لينك اتشال من سطر لوحده مايسيبش فراغ.
  return text.replace(/\n(?:[ \t]*\n){2,}/g, "\n\n").trimEnd();
}
