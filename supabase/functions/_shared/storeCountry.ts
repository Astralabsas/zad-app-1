// Which shop and which country a message or a link is about. A chain like Carrefour is a different site in every
// country, so the customer's own country decides (owner, 26/12: an Egyptian customer was sent Carrefour Turkey).
// Pure matching data, no network.

import { namesOtherCountry } from "../zad-core-intelligence/liveDeals.ts";

/** `zad_popular_stores.store_key` by the names people write, after the spelling is folded. SHEIN is not here: its
 *  links come only from the owner's own list (commissionLinks.ts). */
const STORES: Record<string, string> = {
  carrefour: "كارفور|كرفور|كارفوور|carrefour", amazon: "امازون|amazon", noon: "نون|noon", talabat: "طلبات|talabat",
  lulu: "لولو|لولو هايبر|lulu", jarir: "جرير|مكتبه جرير|jarir", extra: "اكسترا|extra", hungerstation: "هنقرستيشن|هنجرستيشن|hungerstation",
  sharaf_dg: "شرف دي جي|sharaf dg", xcite: "اكسايت|xcite", trendyol: "ترنديول|trendyol", hepsiburada: "hepsiburada", n11: "n11",
  migros: "ميجروس|migros", getir: "جيتير|getir",
};
const COUNTRIES: Record<string, { said: string; name: string }> = {
  EG: { said: "مصر", name: "مصر" }, SA: { said: "السعوديه", name: "السعودية" }, AE: { said: "الامارات|دبي", name: "الإمارات" },
  KW: { said: "الكويت", name: "الكويت" }, QA: { said: "قطر", name: "قطر" }, BH: { said: "البحرين", name: "البحرين" },
  OM: { said: "سلطنه عمان|عمان", name: "عمان" }, TR: { said: "تركيا", name: "تركيا" },
};

export const STORE_NAMES = Object.values(STORES).join("|");
export const COUNTRY_NAMES_SAID = Object.values(COUNTRIES).map((c) => c.said).join("|");

const fold = (s: string) =>
  s.replace(/[\u064B-\u0652\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").toLowerCase().trim();
const keyFor = (names: Array<[string, string]>, said: string) => names.find(([, w]) => w.split("|").includes(fold(said)))?.[0] ?? null;

export const storeKeyOf = (said: string): string | null => keyFor(Object.entries(STORES), said);
export const countryOf = (said: string): string | null => keyFor(Object.entries(COUNTRIES).map(([k, c]) => [k, c.said]), said);
export const countryName = (code: string): string | null => COUNTRIES[code]?.name ?? null;

/** A country in a link: its own ending, or its name in the host or the path (`carrefouruae.com`, `/egypt-en/`). */
const IN_LINK: Record<string, RegExp> = {
  EG: /\.eg(?:\/|$)|egypt/, SA: /\.sa(?:\/|$)|ksa|saudi/, AE: /\.ae(?:\/|$)|uae|emirates/, KW: /\.kw(?:\/|$)|kuwait/,
  QA: /\.qa(?:\/|$)|qatar/, BH: /\.bh(?:\/|$)|bahrain/, OM: /\.om(?:\/|$)|\/oman/, TR: /\.tr(?:\/|$)|carrefoursa\.|turkey|turkiye/,
  MA: /\.ma(?:\/|$)|maroc|morocco/, TN: /\.tn(?:\/|$)/, JO: /\.jo(?:\/|$)|jordan/, LB: /\.lb(?:\/|$)|lebanon/, PK: /\.pk(?:\/|$)|pakistan/,
  FR: /\.fr(?:\/|$)/, ES: /\.es(?:\/|$)/, IT: /\.it(?:\/|$)/,
};
const SHOPPING = /لينك|رابط|موقع|سعر|اسعار|بكام|بكم|عرض|عروض|اشتري|شراء|متجر|محل|link|price|offer|store|shop/;

/** Search hits without the shops of other countries, when the message is about shopping. A country the customer named
 *  counts as theirs. */
export function dropForeignShops<T extends { title: string; url: string }>(hits: T[], country: string | null, said: string): T[] {
  const words = fold(said);
  if (!country || !SHOPPING.test(words)) return hits;
  const mine = new Set([country.toUpperCase(), ...Object.entries(COUNTRIES)
    .filter(([, c]) => new RegExp(`(?:^|\\s)(?:في |ل)?(?:${c.said})(?=\\s|$|[؟?!.،])`).test(words) && !new RegExp(`(?:مش|مو|غير) (?:في )?(?:${c.said})`).test(words))
    .map(([k]) => k)]);
  return hits.filter((h) => {
    const link = h.url.toLowerCase().replace(/^https?:\/\//, "").split(/[?#]/)[0];
    const at = Object.keys(IN_LINK).filter((k) => IN_LINK[k].test(link));
    if (at.length) return at.some((k) => mine.has(k));
    return [...mine].some((k) => !namesOtherCountry(h.title, k));
  });
}
