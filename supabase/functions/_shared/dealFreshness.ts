// dealFreshness.ts — بوابة العرض القديم أو اللي مالوش مصدر موثوق (E31-هـ).
//
// بلاغ حي: «بطاطس زنجر – كنتاكي — ١٣ ج» من arabicmenu.net، صفحة منيو قديمة من غير تاريخ صلاحية. القاعدتين:
//   ١. صفحة عنوانها أو كلامها أو رابطها فيه سنة قبل السنة الحالية، أو تاريخ نشرها أقدم من ٣٠ يوم = مرفوضة.
//   ٢. من غير valid_until ساري لازم مصدر موثوق: نشرة/شريك/أكونت المحل، أو دومين محل أو تطبيق توصيل معروف.
// نقي: مفيش شبكة، و[now] جاي من اللي بينادي.

import { OFFER_LINK_DOMAINS } from "../zad-brain/notificationOffers.ts";

export const MAX_PUBLISHED_AGE_DAYS = 30;

/** سنة أقدم من كده في نص عرض غالباً وزن أو قدرة («٢٠٠٠ وات») مش تاريخ. */
const OLDEST_YEAR = 2010;

/** مواقع المحلات نفسها اللي في الكود (dealLink.ts STORE_SEARCH وofficialFlyers.ts)، فوق دومينات notificationOffers. */
const STORE_DOMAINS = [
  "carrefouregypt.com", "carrefourksa.com", "spinneys-egypt.com", "danube.sa", "seoudisupermarket.com",
  // قايمة المالك (٢٠٢٦-١٢-٠٢): توصيل وسوبرماركت مصر والسعودية، فوق اللي في OFFER_LINK_DOMAINS.
  "ananinja.com", "ninja.sa", "keeta.com", "mykeeta.com", "toyou.io", "panda.com.sa", "tamimimarkets.com", "kazyon.com", "jarir.com",
];

/**
 * أنواع مصدر هي نفسها المحل أو شريك أو سعر من فواتير العملاء. instagram: أكونت المحل بيعدّي من غير تاريخ، والهاشتاج
 * بيتفلتر وقت الإدخال (readStoreDeals) لأن الصف المتخزّن مابيقولش جه منين. youtube وtiktok وsearch لأ: أي حد بينشرهم.
 */
const TRUSTED_KINDS = new Set(["flyer", "partner", "receipt", "email", "instagram"]);

const latinDigits = (s: string) =>
  s.replace(/[٠-٩۰-۹]/g, (d) => String((d.charCodeAt(0) - (d <= "٩" ? 0x660 : 0x6f0))));

const PRICE_AFTER =
  /^\s*(جنيه|جنيها|ج\.م|ج(?!\p{L})|ريال|ر\.س|درهم|دينار|جرام|جم(?!\p{L})|مل(?!\p{L})|وات|(EGP|SAR|AED|QAR|KWD|LE|SR|ml|mah|kcal|g|w)(?![a-z])|L\.E|﷼|⃁)/iu;
const PRICE_BEFORE = /((?<![a-z])(EGP|SAR|AED|QAR|KWD|LE|SR|price)|ر\.س|ج\.م|﷼|⃁|(?<!\p{L})(بسعر|السعر|سعره|بـ))\s*[:：]?\s*$/iu;

/** النص فيه سنة قبل [year]؟ السعر («٢٠٢٤ جنيه») والوزن مش سنة. */
function namesOldYear(text: string, year: number): boolean {
  const t = latinDigits(text);
  for (const m of t.matchAll(/(?<![0-9a-z])20\d\d(?![0-9a-z]|[.,]\d)/gi)) {
    const y = Number(m[0]);
    if (y < OLDEST_YEAR || y >= year) continue;
    if (PRICE_AFTER.test(t.slice(m.index + 4)) || PRICE_BEFORE.test(t.slice(0, m.index))) continue;
    return true;
  }
  return false;
}

const parseUrl = (raw: unknown): URL | null => {
  try {
    return typeof raw === "string" ? new URL(raw) : null;
  } catch {
    return null;
  }
};

/** المسار بس: الـquery فيها أرقام صور ومعرّفات. */
function pathOf(url: string): string {
  const path = parseUrl(url)?.pathname ?? "";
  try {
    return decodeURIComponent(path);
  } catch {
    return path;
  }
}

export function isTrustedDealUrl(raw: unknown): boolean {
  const u = parseUrl(raw);
  if (!u || u.protocol !== "https:" || u.username || u.password || u.port) return false;
  const host = u.hostname.toLowerCase();
  return [...OFFER_LINK_DOMAINS, ...STORE_DOMAINS].some((d) => host === d || host.endsWith(`.${d}`));
}

export interface OfferEvidence {
  /** العنوان والكلام واسم الصنف. */
  texts?: ReadonlyArray<string | null | undefined>;
  url?: string | null;
  published?: string | null;
  validUntil?: string | null;
  /** المصدر هو المحل نفسه أو شريك (نشرة، أكونته). رابط ملفه فيه أرقام مش سنين. */
  official?: boolean;
}

export type OfferRefusal = "old_year" | "old_post" | "expired" | "no_end_date";

/** ليه العرض مرفوض، أو null لو ينفع. */
export function offerRefusal(e: OfferEvidence, now: Date): OfferRefusal | null {
  const year = now.getUTCFullYear();
  if ((e.texts ?? []).some((t) => t && namesOldYear(t, year))) return "old_year";
  if (!e.official && e.url && namesOldYear(pathOf(e.url), year)) return "old_year";
  const published = e.published ? Date.parse(e.published) : NaN;
  if (now.getTime() - published > MAX_PUBLISHED_AGE_DAYS * 86_400_000) return "old_post";
  if (e.validUntil) return e.validUntil.slice(0, 10) >= now.toISOString().slice(0, 10) ? null : "expired";
  return e.official === true || isTrustedDealUrl(e.url) ? null : "no_end_date";
}

/** العرض ينفع يتعرض على عميل؟ */
export function acceptOffer(e: OfferEvidence, now: Date): boolean {
  return offerRefusal(e, now) === null;
}

/** صف zad_deals وقت القراية — الصفوف المتخزّنة قبل البوابة بتتفلتر هنا. */
export function acceptStoredDeal(
  row: { item_name?: string | null; source_kind: string; source_url?: string | null; valid_until?: string | null },
  now: Date,
): boolean {
  return acceptOffer({
    texts: [row.item_name],
    url: row.source_url,
    validUntil: row.valid_until,
    official: TRUSTED_KINDS.has(row.source_kind),
  }, now);
}
