// chatShop.ts — «عايز أشتري كذا» (بند ٥٢): لينك الشرا المربوط بعمولة المالك الأول، وإلا بحث المتاجر المحلية، ومعاه
// أي سعر معروف بمصدره. كله نقي. لينكات أمازون بتتبني من amazonMarket.ts وبتعدّي على commissionLinks.ts في الرد.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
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
  found_at?: string | null;
}

const AMAZON_STORE = /amazon|امازون|أمازون/i;
const TRENDYOL_STORE = /trendyol|ترنديول/i;

/**
 * لينكات شرا [item] في [country]: بلد ليه تاج ⇒ منتج الكتالوج المتحقق منه، وإلا بحث أمازون بالتاج. من غير تاج ⇒
 * المتاجر المحلية (تركيا بس حالياً) من غير أي عمولة. محل تاني اتطلب = مفيش. من غير صنف = مفيش.
 */
export function shopOptions(
  country: string, store: string, item: string, catalog: readonly CatalogRow[], env: Env,
): ShopOption[] {
  const term = item.trim();
  const wantStore = store.trim();
  if (!term) return [];
  if (!ownerTag(country, env)) {
    const local = localStoreSearch(country, term).map((l) => ({ store: l.store, title: term, url: l.url, affiliate: false }));
    if (!wantStore) return local;
    return local.filter((l) =>
      (AMAZON_STORE.test(wantStore) && /amazon/i.test(l.store)) ||
      (TRENDYOL_STORE.test(wantStore) && /trendyol/i.test(l.store)) ||
      l.store.toLowerCase().includes(wantStore.toLowerCase())
    );
  }
  if (wantStore && !AMAZON_STORE.test(wantStore)) return [];
  const market = marketFor(country, env);
  const product = matchCatalog({ name: term, reason: "", score: 0, days_left: null }, [...catalog]) as
    | (CatalogRow & { asin_verified: boolean | null }) | null;
  const verified = product?.asin && product.asin_verified ? product : null;
  const url = commissionAmazonUrl(verified ? productUrl(market, verified.asin!) : searchUrl(market, term), { country, env });
  return url ? [{ store: "Amazon", title: verified?.product_name_ar ?? term, url, affiliate: true }] : [];
}

/** سطر السعر المعروف من النت، أو null. */
export function webPriceLine(row: WebPriceRow | null): string | null {
  if (!row) return null;
  const low = Number(row.price_low);
  const high = Number(row.price_high);
  if (!Number.isFinite(low) || low <= 0) return null;
  const range = Number.isFinite(high) && high > low ? `${low}–${high}` : `${low}`;
  const source = row.sources?.find((s) => /^https:\/\//.test(String(s?.url ?? "")))?.url;
  if (!source) return null;
  const day = row.found_at && /^\d{4}-\d{2}-\d{2}/.test(row.found_at) ? ` يوم ${row.found_at.slice(0, 10)}` : "";
  return `- ${row.name}: ${range} ${row.currency}${row.store ? ` — ${row.store}` : ""} (بحث نت${day}) — ${source}`;
}

/** صاحب الفيديو من لينك تيك توك، وإلا اسم الصفحة المتخزن. */
export function pickAuthor(url: string, store: string | null): string | null {
  return /tiktok\.com\/(@[\w.]+)\//.exec(url)?.[1] ?? (store?.trim() || null);
}

// «تحب أدوّرلك؟» (بند ٥٢) و«تحب أرشحلك خروجة؟» (بند ٢١): كل واحدة مرة في المحادثة، و«لأ» بتتفتكر بين المحادثات.
const ASK = "(تحب|تحبي|تبي|تبغي|تبغى|تبغا|عايزني|عاوزني|تريدني)[^.!؟?\\n]{0,20}";
export type OfferKind = "search" | "outing";

const OFFERS: Array<[OfferKind, RegExp]> = [
  ["search", new RegExp(`${ASK}(أ|ا)دو[ّ]?ر[^.!؟?\\n]{0,40}[؟?]`, "u")],
  ["outing", new RegExp(`${ASK}(أ|ا)(رشح|قترح)[^.!؟?\\n]{0,20}(خروج|فسح|مطعم|سينما|سفر|رحل)[^.!؟?\\n]{0,30}[؟?]`, "u")],
];

/** العروض اللي في النص ده. نقي. */
export function offeredIn(text: string): OfferKind[] {
  return OFFERS.filter(([, re]) => re.test(text)).map(([kind]) => kind);
}

/** اللي اتعرض في الرد النهائي اللي العميل هيقراه، ولسه ماكانش متسجل. نقي. */
export function shownInFinalReply(finalReply: string, offeredBefore: ReadonlySet<string>): OfferKind[] {
  return offeredIn(finalReply).filter((k) => !offeredBefore.has(k));
}

/** يشيل العرض من الرد لو اتعرض قبل كده في المحادثة، أو العميل قال لأ عليه قبل كده. نقي. */
export function dropRepeatSearchOffer(reply: string, earlierReplies: string, declined: ReadonlySet<string> = new Set()): string {
  let out = reply;
  for (const [kind, offer] of OFFERS) {
    if (declined.has(kind) || offer.test(earlierReplies)) out = out.replace(new RegExp(offer.source, "gu"), "");
  }
  if (out === reply) return reply;
  return out.replace(/[ \t]+$/gm, "").replace(/\n{3,}/g, "\n\n").trim() || reply;
}

// «لأ» صريحة وبس: «لا، عايز خلاط» طلب مش رفض، و«مش دلوقتي» تأجيل مش لأ.
const NO = /^(لا|لأ|لاء|لا لا|no|nope)([ ،,]+(شكرا|شكراً|تسلم|مرسي|خلاص|مش عايز|مش عاوز|ما ابغى|ما أبغى|ما ابي|ما أبي|مش محتاج|يا زاد|thanks|thank you))*$|^(مش عايز|مش عاوز|ما ابغى|ما ابي|ما أبغى|ما أبي|مش محتاج)( شكرا| شكراً| خلاص)?$/i;

/** اللي العميل رفضه دلوقتي: رسالته «لأ» وبس، وآخر رد لزاد كان فيه العرض. نقي. */
export function declinedNow(message: string, lastReply: string): OfferKind[] {
  const text = message.trim().replace(/[.!؟?…]+$/u, "").replace(/\s+/g, " ");
  return NO.test(text) ? offeredIn(lastReply) : [];
}

// بيتحفظ في ذاكرة العميل (zad_memory) من غير جدول جديد: بيشوفه ويمسحه من «زاد عارف عني إيه» فيرجع يتعرض.
export const OFFER_DECLINED_SCOPE = "offer_declined";
const NOTE: Record<OfferKind, string> = {
  search: "قال لأ على «تحب أدوّرلك؟» — ماتعرضش عليه تدوّر من نفسك",
  outing: "قال لأ على اقتراح الخروجات والمطاعم — ماتعرضهاش من نفسك",
};

// بند ٢١: العرض «مرة وبعدين اسكت» — اتعرض مرة قبل كده (في أي محادثة) ⇒ ماينعرضش تاني أبداً.
export const OFFER_SHOWN_SCOPE = "offer_shown";
const SHOWN_NOTE: Record<OfferKind, string> = {
  search: "عرض «تحب أدوّرلك؟» قبل كده — ماتعرضهوش تاني أبداً، حتى في محادثة جديدة",
  outing: "عرض اقتراح الخروجات والمطاعم قبل كده — ماتعرضهوش تاني أبداً، حتى في محادثة جديدة",
};

async function rememberKinds(sb: SupabaseClient, userId: string, scope: string, notes: Record<OfferKind, string>, kinds: readonly OfferKind[]): Promise<void> {
  for (const kind of kinds) {
    // الرفض والعرض الاتنين من لفة شات.
    const { error } = await sb.rpc("zad_memory_upsert_sourced", {
      p_user: userId, p_scope: scope, p_note: notes[kind], p_source: "model", p_conf: 1, p_family_id: null, p_valid_until: null,
    });
    if (error) console.warn(`[${scope}] write failed:`, error.message);
  }
}

/** فشل القراية = مفيش رفض/عرض متسجل (فلتر المحادثة لسه شغال). */
async function loadKinds(sb: SupabaseClient, userId: string, scope: string, notes: Record<OfferKind, string>): Promise<Set<string>> {
  try {
    const { data } = await sb.from("zad_memory").select("note").eq("user_id", userId)
      .eq("scope", scope).is("superseded_by", null).limit(10);
    const found = new Set(((data ?? []) as Array<{ note: string }>).map((r) => r.note));
    return new Set((Object.keys(notes) as OfferKind[]).filter((k) => found.has(notes[k])));
  } catch {
    return new Set();
  }
}

export async function rememberDeclined(sb: SupabaseClient, userId: string, kinds: readonly OfferKind[]): Promise<void> {
  await rememberKinds(sb, userId, OFFER_DECLINED_SCOPE, NOTE, kinds);
}

export async function loadDeclined(sb: SupabaseClient, userId: string): Promise<Set<string>> {
  return loadKinds(sb, userId, OFFER_DECLINED_SCOPE, NOTE);
}

/** العروض اللي اتعرضت قبل كده (أي محادثة) بعد ما اتكتبت دلوقتي. */
export async function rememberShown(sb: SupabaseClient, userId: string, kinds: readonly OfferKind[]): Promise<void> {
  await rememberKinds(sb, userId, OFFER_SHOWN_SCOPE, SHOWN_NOTE, kinds);
}

/** اللي ماينعرضش تاني: رفض «لأ» متسجل، أو عرض قبل كده. فشل القراية = مفيش حاجة متسجلة. */
export async function loadOffered(sb: SupabaseClient, userId: string): Promise<Set<string>> {
  const [declined, shown] = await Promise.all([loadDeclined(sb, userId), loadKinds(sb, userId, OFFER_SHOWN_SCOPE, SHOWN_NOTE)]);
  return new Set([...declined, ...shown]);
}
