// «أشتري إيه ومنين وإيه الأرخص؟»: the whole list in one answer, from the tables, before the model. There was one tool per
// item, another for the shops and none for the list, so the free model answered in general words.
//
// Pantry and shopping list are judged together by the same restock judge; prices come with their shop, source and date,
// or «مش معروف». Quantities come only from receipts (never invented), and stock availability today is never claimed.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { acceptStoredDeal } from "../_shared/dealFreshness.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { dueAfterDays, priorCycleDays, type RestockVerdict } from "../_shared/restockCycle.ts";
import { homeMap } from "./crowdFloor.ts";
import { normalizeItemName, productFamilyOf } from "./lowStock.ts";
import { identifyProduct } from "../_shared/productKind.ts";
import { medicineKey, type MedicinePrice } from "./medicinePrice.ts";
import { medicineLow, type MedicineRow } from "./medicineStock.ts";
import {
  loadPaidRows,
  type OwnShopPrice,
  ownShopPrices,
  type PaidBefore,
  paidBefore,
  type PaidRow,
  type UsualBuy,
  usualBuy,
} from "./ownPurchasePrice.ts";
import { type JudgedRow, loadRestockVerdicts } from "./restockJudge.ts";
import { sameStore } from "./shared.ts";
import { dealCountry, NEARBY_POINT_MAX_AGE_DAYS } from "./tasteDeals.ts";
import { WEB_PRICE_TTL_DAYS, webPrice } from "./webPrice.ts";
import { type WhereDeal, type WhereReport, type WhereToBuy, WHERE_WINDOW_DAYS, whereToBuy } from "./whereToBuy.ts";

export { asksShopPlan } from "./shopAsk.ts";

export interface PlanQty {
  /** Quantity to buy (per trip for fresh cadence, or total for the requested days). */
  amount: number;
  unit: string | null;
  /** For fresh perishables when cycleDays < days: buy every N days instead of bulk. */
  everyDays?: number;
  times?: number;
}

export interface PlanOffer {
  shop: string;
  price: number;
  from: string;
  what?: string;
  unit?: string | null;
  comparable?: boolean;
}

export interface PlanItem {
  name: string;
  /** What this home paid last, in the same currency. */
  paid?: { price: number; at: string | null; stale?: boolean; shop?: string | null } | null;
  /** The cheapest price known in a shop, with what it was read from. */
  best?: PlanOffer | null;
  /** Valid priced shop candidates for 1-or-2-shop planning. */
  offers?: PlanOffer[];
  /** Restock cycle in days (learned or prior). */
  cycleDays?: number | null;
  /** True when cycleDays is a prior estimate (no purchase history). */
  cycleEstimated?: boolean;
  /** True for fresh perishables (bread, dairy, produce, meat/fish/eggs). */
  fresh?: boolean;
  /** Computed quantity from receipts, or null if no receipt exists (never invented). */
  qty?: PlanQty | null;
  /** True when receipts had no quantity for this item. */
  qtyUnknown?: boolean;
  /** Shopping trips for this item within the plan. */
  priceMultiplier?: number;
  /** Item priority bucket: 0=fresh food, 1=other food, 2=household/cleaning, 3=clothes/non-food. */
  bucket?: number;
}

export interface NearShop { name: string; distance_meters: number }

export interface ShopPlan {
  medicines: string[];
  low: PlanItem[];
  listed: PlanItem[];
  /** Things past the limit, by name only. */
  more: string[];
  /** Items on the shopping list that are still stocked in pantry and can wait past `days`. */
  canWait?: string[];
  currency: string;
  near: NearShop[];
  /** How old the point is; null = no point, or one too old to use. */
  pointHours: number | null;
  /** Horizon in days (default 7). */
  days?: number;
  /** True when user asked a bare/ambiguous "plan" question. */
  bare?: boolean;
}

export interface ShopPlanOptions {
  days?: number | null;
  bare?: boolean;
}

export interface SelectedPlanEntry {
  name: string;
  source: "low" | "listed";
  category?: string | null;
  cycleDays: number | null;
  cycleEstimated: boolean;
  fresh: boolean;
  essential: boolean;
  bucket: number;
}

export interface BuiltPlanSelection {
  low: SelectedPlanEntry[];
  listed: SelectedPlanEntry[];
  more: string[];
  canWait: string[];
}

export interface WebPriceCandidate {
  shop: string;
  low: number;
  high: number;
  at: string;
  live?: boolean;
}

export interface ShopStop {
  shop: string;
  items: string[];
  knownTotal: number;
}

export interface TripSuggestion {
  stops: ShopStop[];
  coveredCount: number;
  totalItems: number;
  knownTotal: number;
  pricedCount: number;
  unpricedCount: number;
}

const MAX_ITEMS = 10;
const DEFAULT_DAYS = 7;
const MAX_DAYS = 60;
const STALE_PRICE_DAYS = 45;
const MAX_TEXT_CHARS = 2950;
const DAY_MS = 86_400_000;

const norm = (s: string) =>
  s.toLowerCase().replace(/[ًٌٍَُِّْـ]/g, "").replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/\s+/g, " ").trim();

const CLOTHES_NON_FOOD_RE =
  /(?:^| )(?:ال)?(?:هدوم|ملابس|لبس|قميص|بنطلون|تيشيرت|تي شيرت|فستان|جاكيت|جزم|جزمه|حذاء|شراب|كوتشي|شنط|شنطه|حقيبه|ساعه|اكسسوار|اكسسوارات|موبايل|جوال|تليفون|لابتوب|شاحن|سماعه|ادوات|مفك|لمبه|بطاريه|لعبه|العاب|كتاب|كتب|دفتر|قلم (?:رصاص|جاف|حبر)|هديه|مفروشات|ملايه|فوطه|غير غذائي|clothes|shirt|shoes|jacket|pants|phone|gadget)(?= |$)/;
const CLOTHES_CAT_RE = /(?:ملابس|هدوم|الكترونيات|اجهزه|ادوات|غير غذائي|اثاث|مفروشات)/;

const HOUSEHOLD_RE =
  /(?:منظف|منظفات|مسحوق|صابون|كلور|ديتول|مطهر|اريال|تايد|برسيل|داوني|شامبو|بلسم|معجون|فرشه|مزيل|رول اون|كريم|لوشن|عطر|كولونيا|مناديل|محارم|حفاض|بامبرز|فوط صحيه|سلك مواعين|اسفنجه|بريل|فيري|detergent|soap|shampoo|tissue|diaper)/;
const HOUSEHOLD_CAT_RE = /(?:منظفات|عنايه|العنايه|نظافه)/;

const FRESH_RE =
  /(?:عيش|خبز|صامولي|فينو|توست|بلدي|لبن|حليب|زبادي|رايب|روب|طماطم|خيار|بطاطس|بصل|خس|جزر|فلفل|كوسه|جرجير|بقدونس|ملوخيه|سبانخ|باذنجان|كوسا|فاصوليا خضرا|موز|برتقال|يوسفي|تفاح|عنب|فراوله|مانجو|بطيخ|كمثري|خوخ|جوافه|فاكه|خضار|فواكه|فراخ|دجاج|لحم|لحمه|سمك|جمبري|كفته|بانيه|كبده|سجق|بيض|bread|milk|yogh?urt|vegetable|fruit|chicken|meat|fish|egg)/;
const FRESH_CAT_RE = /(?:البان|خضار|فواكه|لحوم|دواجن|مخبوزات|اسماك)/;

const CASHIER_BAG_RE = /(?:كيس بلاستيك|اكياس بلاستيك|شنط بلاستيك|شنطه كاشير|اكياس كاشير)/;

const day = (iso: string | null | undefined) => iso ? iso.slice(0, 10) : "";
/** The map answers 0 when it did not measure. */
const far = (m: number) => m <= 0 ? "" : m >= 1000 ? `، حوالي ${(m / 1000).toFixed(1)} كم` : `، حوالي ${Math.max(50, Math.round(m / 50) * 50)} متر`;
const fmtNum = (n: number) => Number.isInteger(n) ? String(n) : String(Math.round(n * 100) / 100);
const fmtDays = (d: number) => d === 1 ? "يوم" : d === 2 ? "يومين" : d >= 3 && d <= 10 ? `${d} أيام` : `${d} يوم`;
const fmtTimes = (n: number) => n === 1 ? "مرة" : n === 2 ? "مرتين" : n <= 10 ? `${n} مرات` : `${n} مرة`;
const fmtQty = (amount: number, unit: string | null) => unit ? `${fmtNum(amount)} ${unit}` : `${fmtNum(amount)}`;
const fmtUnpriced = (n: number) => n === 1 ? "وصنف من غير سعر" : n === 2 ? "وصنفين من غير سعر" : n <= 10 ? `و${n} أصناف من غير سعر` : `و${n} صنف من غير سعر`;

export function normalizePlanDays(days?: number | null): number {
  if (typeof days !== "number" || !Number.isFinite(days) || days < 1) return DEFAULT_DAYS;
  return Math.min(MAX_DAYS, Math.max(1, Math.round(days)));
}

export function isFreshFood(name: string, category?: string | null, cycleDays?: number | null): boolean {
  const n = norm(name), c = norm(category ?? "");
  if (CLOTHES_NON_FOOD_RE.test(n) || CLOTHES_CAT_RE.test(c) || HOUSEHOLD_RE.test(n) || HOUSEHOLD_CAT_RE.test(c)) return false;
  return FRESH_RE.test(n) || FRESH_CAT_RE.test(c) || (cycleDays !== null && cycleDays !== undefined && cycleDays <= 5);
}

/** 0 = fresh food, 1 = other food/groceries, 2 = household/cleaning, 3 = clothes/non-food. */
export function itemPriorityBucket(name: string, category?: string | null, cycleDays?: number | null): number {
  const n = norm(name), c = norm(category ?? "");
  const prodType = identifyProduct(name).type;
  const knownFood = prodType !== null && prodType !== "مناديل";
  if (!knownFood && (CLOTHES_NON_FOOD_RE.test(n) || CLOTHES_CAT_RE.test(c))) return 3;
  if (!knownFood && (HOUSEHOLD_RE.test(n) || HOUSEHOLD_CAT_RE.test(c))) return 2;
  if (isFreshFood(name, category, cycleDays)) return 0;
  return 1;
}

/** Order buy-now items: fresh/short-cycle food first, other food next, household/cleaning, clothes/non-food strictly last. */
export function orderPlanItems<T extends { name: string; cycleDays?: number | null; bucket?: number; essential?: boolean; source?: "low" | "listed" }>(
  items: readonly T[],
): T[] {
  return [...items].sort((a, b) => {
    const ba = a.bucket ?? itemPriorityBucket(a.name, null, a.cycleDays);
    const bb = b.bucket ?? itemPriorityBucket(b.name, null, b.cycleDays);
    if (ba !== bb) return ba - bb;
    const ca = a.cycleDays ?? 999;
    const cb = b.cycleDays ?? 999;
    if (ca !== cb) return ca - cb;
    if (a.essential !== b.essential) return a.essential ? -1 : 1;
    if (a.source !== b.source) return a.source === "low" ? -1 : 1;
    return 0;
  });
}

function familyKey(name: string): string {
  return productFamilyOf(name) ?? normalizeItemName(name);
}

/**
 * Judge pantry rows and open shopping list together:
 * - Deduplicates across pantry + list by `productFamilyOf` (or normalized name).
 * - Skips pantry `occasional` and `not_restocked` items.
 * - Shopping-list items still stocked in pantry and not due within `days` go to `canWait`.
 * - Pantry items due now OR due within `days` go to `low`; remaining list items go to `listed`.
 * - Globally ordered (shortest-cycle fresh food first, clothes/non-food last), capped at `MAX_ITEMS` with overflow in `more`.
 */
export function buildPlanItems(
  pantry: readonly JudgedRow[],
  listedNames: readonly string[],
  occasional: Iterable<string>,
  judge: (row: JudgedRow) => RestockVerdict,
  days = DEFAULT_DAYS,
): BuiltPlanSelection {
  const horizon = normalizePlanDays(days);
  const occSet = new Set([...occasional].filter((n) => !!n?.trim()).map(normalizeItemName));

  interface PantryGroup {
    key: string;
    name: string;
    rows: number;
    category: string | null;
    /** True if every row in this product family is due now or will become due within `horizon`. */
    neededFromPantry: boolean;
    /** True if every row in this family is due or needed within `horizon` (including stocked rows with known cycle < horizon). */
    neededIfListed: boolean;
    /** True if all rows are marked occasional (from pantry mode or occasional list). */
    allOccasional: boolean;
    hasStock: boolean;
    cycleDays: number | null;
    hasHistory: boolean;
    essential: boolean;
  }

  const groups = new Map<string, PantryGroup>();
  for (const row of pantry) {
    const name = row.item_name?.trim();
    if (!name) continue;
    const qty = Number(row.quantity);
    if (!Number.isFinite(qty) || qty < 0) continue;
    const v = judge(row);
    if (v.reason === "not_restocked") continue;

    const isOcc = v.reason === "occasional" || occSet.has(normalizeItemName(name));
    const dueWithinPantry = !isOcc && (
      v.due ||
      (v.daysSinceBought !== null && v.cycleDays !== null && v.daysSinceBought + horizon >= dueAfterDays(v.cycleDays, v.essential))
    );
    const dueWithinListed = v.due || (
      v.daysSinceBought !== null && v.cycleDays !== null
        ? v.daysSinceBought + horizon >= dueAfterDays(v.cycleDays, v.essential)
        : v.reason === "stocked"
        ? (v.cycleDays !== null && horizon >= dueAfterDays(v.cycleDays, v.essential))
        : isOcc && qty <= 0
    );

    const fam = productFamilyOf(name);
    const key = fam ?? normalizeItemName(name);
    const prev = groups.get(key);
    if (prev) {
      prev.rows += 1;
      if (fam) prev.name = fam;
      prev.neededFromPantry = prev.neededFromPantry && dueWithinPantry;
      prev.neededIfListed = prev.neededIfListed && dueWithinListed;
      prev.allOccasional = prev.allOccasional && isOcc;
      prev.hasStock = prev.hasStock || qty > 0;
      if (v.cycleDays !== null && (prev.cycleDays === null || v.cycleDays < prev.cycleDays)) prev.cycleDays = v.cycleDays;
      prev.hasHistory = prev.hasHistory || v.daysSinceBought !== null;
      prev.essential = prev.essential || v.essential;
      if (!prev.category && row.category) prev.category = row.category;
    } else {
      groups.set(key, {
        key,
        name,
        rows: 1,
        category: row.category ?? null,
        neededFromPantry: dueWithinPantry,
        neededIfListed: dueWithinListed,
        allOccasional: isOcc,
        hasStock: qty > 0,
        cycleDays: v.cycleDays,
        hasHistory: v.daysSinceBought !== null,
        essential: v.essential,
      });
    }
  }

  const seenBuy = new Set<string>();
  const buyCandidates: SelectedPlanEntry[] = [];
  const canWait: string[] = [];
  const seenWait = new Set<string>();

  // 1) Process shopping list items against pantry groups.
  for (const raw of listedNames) {
    const name = raw.trim();
    if (!name) continue;
    if (CASHIER_BAG_RE.test(norm(name))) continue;
    const key = familyKey(name);
    if (seenBuy.has(key) || seenWait.has(key)) continue;

    const g = groups.get(key);
    if (g) {
      if (!g.neededIfListed && !(g.allOccasional && !g.hasStock)) {
        seenWait.add(key);
        canWait.push(name);
        continue;
      }
      seenBuy.add(key);
      const cycle = g.cycleDays ?? priorCycleDays(name, g.category);
      buyCandidates.push({
        name: g.rows > 1 ? g.name : name,
        source: g.neededFromPantry ? "low" : "listed",
        category: g.category,
        cycleDays: cycle,
        cycleEstimated: !g.hasHistory,
        fresh: isFreshFood(name, g.category, cycle),
        essential: g.essential,
        bucket: itemPriorityBucket(name, g.category, cycle),
      });
    } else {
      seenBuy.add(key);
      const cycle = priorCycleDays(name);
      buyCandidates.push({
        name,
        source: "listed",
        cycleDays: cycle,
        cycleEstimated: true,
        fresh: isFreshFood(name, null, cycle),
        essential: false,
        bucket: itemPriorityBucket(name, null, cycle),
      });
    }
  }

  // 2) Process remaining pantry groups that are due now or within `horizon`.
  for (const g of groups.values()) {
    if (seenBuy.has(g.key) || seenWait.has(g.key)) continue;
    if (g.allOccasional || !g.neededFromPantry) continue;
    seenBuy.add(g.key);
    const cycle = g.cycleDays ?? priorCycleDays(g.name, g.category);
    buyCandidates.push({
      name: g.name,
      source: "low",
      category: g.category,
      cycleDays: cycle,
      cycleEstimated: !g.hasHistory,
      fresh: isFreshFood(g.name, g.category, cycle),
      essential: g.essential,
      bucket: itemPriorityBucket(g.name, g.category, cycle),
    });
  }

  const ordered = orderPlanItems(buyCandidates);
  const kept = ordered.slice(0, MAX_ITEMS);
  const more = ordered.slice(MAX_ITEMS).map((e) => e.name);
  return {
    low: kept.filter((e) => e.source === "low"),
    listed: kept.filter((e) => e.source === "listed"),
    more,
    canWait,
  };
}

/** Quantity to buy over `days` days from receipts ONLY. Never invents a quantity when `usual` is null. */
export function computeItemQty(
  usual: UsualBuy | null,
  days: number,
  cycleDays: number | null,
  fresh: boolean,
): { qty: PlanQty | null; qtyUnknown: boolean; priceMultiplier: number } {
  const horizon = normalizePlanDays(days);
  if (!usual || !(usual.quantity > 0)) {
    return { qty: null, qtyUnknown: true, priceMultiplier: 1 };
  }
  const trips = cycleDays && cycleDays > 0 ? Math.max(1, Math.round(horizon / cycleDays)) : 1;
  if (fresh && cycleDays && cycleDays > 0 && trips > 1) {
    return {
      qty: { amount: usual.quantity, unit: usual.unit, everyDays: cycleDays, times: trips },
      qtyUnknown: false,
      priceMultiplier: trips,
    };
  }
  return {
    qty: { amount: Math.round(usual.quantity * trips * 100) / 100, unit: usual.unit },
    qtyUnknown: false,
    priceMultiplier: trips,
  };
}

/**
 * Sanity check for web prices:
 * - A range whose top is over 3x its bottom is not a price.
 * - If the customer has their own price (`ownRef`), a web price > 3x or < 1/3 of it is ignored.
 */
export function validWebPrice(low: number, high: number, ownRef?: number | null): boolean {
  if (!Number.isFinite(low) || !Number.isFinite(high) || low <= 0 || high < low) return false;
  if (high > low * 3) return false;
  if (typeof ownRef === "number" && Number.isFinite(ownRef) && ownRef > 0) {
    if (high > ownRef * 3 || high < ownRef / 3) return false;
  }
  return true;
}

const isStaleDate = (iso: string | null | undefined, now: number): boolean => {
  if (!iso) return false;
  const t = Date.parse(iso);
  return Number.isFinite(t) && (now - t) / DAY_MS > STALE_PRICE_DAYS;
};

/** Pick the cheapest valid price across own shops, valid offers, crowd reports, and validated web price. */
export function pickBestPrice(input: {
  ownShops: readonly OwnShopPrice[];
  before: PaidBefore | null;
  where: WhereToBuy;
  web: WebPriceCandidate | null;
  now: number;
}): {
  best: PlanOffer | null;
  offers: PlanOffer[];
  paid: PlanItem["paid"];
  ownRef: number | null;
} {
  const { ownShops, before, where, web, now } = input;
  const ownByRecent = [...ownShops].sort((a, b) => String(b.at ?? "").localeCompare(String(a.at ?? "")));
  const latestOwn = ownByRecent[0] ?? null;
  const ownRef = latestOwn?.unitPrice ?? before?.price ?? null;

  const hasIncomparableOwn = ownShops.some((o) => !o.comparable);
  const comparableOwn = ownShops.filter((o) => o.comparable);

  const ownOffer = (o: OwnShopPrice): PlanOffer => {
    const stale = isStaleDate(o.at, now);
    const from = o.at
      ? `من فاتورتك يوم ${day(o.at)}${stale ? " (ممكن يكون اتغيّر)" : ""}`
      : "من فاتورتك";
    return { shop: o.shop, price: o.unitPrice, from, unit: o.unit, comparable: o.comparable };
  };

  const ranked: Array<PlanOffer & { stale?: boolean; rankTie: number }> = [];
  // Only rank own shops by price when they are comparable.
  for (const o of comparableOwn) {
    const stale = isStaleDate(o.at, now);
    ranked.push({ ...ownOffer(o), stale, rankTie: stale ? 3 : 0 });
  }
  for (const d of where.deals) {
    ranked.push({
      shop: d.store,
      price: d.price,
      what: d.item,
      from: `عرض${d.until ? ` لحد ${d.until}` : ""}`,
      comparable: true,
      rankTie: 1,
    });
  }
  for (const s of where.stores) {
    if (s.price === null) continue;
    const when = s.days === 0 ? " النهارده" : s.days === 1 ? " امبارح" : s.days > 1 ? ` من ${fmtDays(s.days)}` : "";
    ranked.push({
      shop: s.store,
      price: s.price,
      from: `من فواتير عملاء زاد${when}`,
      comparable: true,
      rankTie: 2,
    });
  }
  if (web && validWebPrice(web.low, web.high, ownRef)) {
    ranked.push({
      shop: web.shop,
      price: web.high,
      from: web.live ? "من بحث النت دلوقتي" : `من بحث النت يوم ${day(web.at)}`,
      comparable: true,
      rankTie: 4,
    });
  }

  ranked.sort((a, b) => a.price - b.price || a.rankTie - b.rankTie);

  let best: PlanOffer | null = null;
  let offers: PlanOffer[] = ranked.map(({ stale: _s, rankTie: _t, ...o }) => o);
  if (offers.length > 0) {
    best = offers[0];
  } else if (hasIncomparableOwn && latestOwn) {
    // Do not rank incomparable own shops as cheaper than each other; surface the most recent without claiming "cheapest".
    best = ownOffer(latestOwn);
    offers = [best];
  }

  const paidPrice = before?.price ?? latestOwn?.unitPrice ?? null;
  const paidAt = before?.at ?? latestOwn?.at ?? null;
  const paid: PlanItem["paid"] = paidPrice !== null
    ? {
      price: paidPrice,
      at: paidAt,
      ...(isStaleDate(paidAt, now) ? { stale: true } : {}),
      ...(latestOwn?.shop ? { shop: latestOwn.shop } : {}),
    }
    : null;

  return { best, offers, paid, ownRef };
}

const WEIGHED_SMALL = /^(?:g|gm|gr|gram|grams|ml|جم|جرام|غرام|غ|مل|ملل|مللي|ملليلتر)$/i;

/**
 * What this item costs over the plan at [o]. A receipt price is per unit, so the whole amount counts. An offer or a web
 * price is for one pack: 500 g is one pack, 2 kg or 2 boxes are two.
 */
function costAt(item: PlanItem, o: PlanOffer): number {
  const trips = item.priceMultiplier ?? 1;
  const total = item.qty ? item.qty.amount * (item.qty.everyDays ? item.qty.times ?? 1 : 1) : trips;
  const perPack = !o.from.startsWith("من فاتورتك") && WEIGHED_SMALL.test(item.qty?.unit?.trim() ?? "");
  return o.price * (perPack ? trips : total);
}

/** Greedy 1-or-2-shop set cover over buy items, with known-only total and explicit count of unpriced items. */
export function planSuggestion(items: readonly PlanItem[]): TripSuggestion {
  const itemShops = items.map((item) => {
    const byShop = new Map<string, { shop: string; price: number }>();
    const list = item.offers?.length ? item.offers : item.best ? [item.best] : [];
    for (const o of list) {
      let key: string | null = null;
      for (const existingKey of byShop.keys()) {
        if (sameStore(existingKey, o.shop)) {
          key = existingKey;
          break;
        }
      }
      const k = key ?? o.shop;
      const cur = byShop.get(k);
      const cost = costAt(item, o);
      if (!cur || cost < cur.price) byShop.set(k, { shop: cur?.shop ?? o.shop, price: cost });
    }
    return { byShop };
  });

  const pickBestShop = (uncoveredIndices: Set<number>): { shopKey: string; shopName: string; indices: number[]; total: number } | null => {
    const stats = new Map<string, { shopName: string; indices: number[]; total: number; excess: number; bestHits: number }>();
    for (const idx of uncoveredIndices) {
      const { byShop } = itemShops[idx];
      const floor = Math.min(...[...byShop.values()].map((v) => v.price));
      for (const [k, v] of byShop.entries()) {
        let canonical = k;
        for (const existing of stats.keys()) {
          if (sameStore(existing, k)) {
            canonical = existing;
            break;
          }
        }
        const entry = stats.get(canonical) ?? { shopName: v.shop, indices: [], total: 0, excess: 0, bestHits: 0 };
        entry.indices.push(idx);
        entry.total += v.price;
        entry.excess += Math.max(0, v.price - floor);
        if (v.price <= floor) entry.bestHits += 1;
        stats.set(canonical, entry);
      }
    }
    const sorted = [...stats.entries()].sort((a, b) =>
      b[1].indices.length - a[1].indices.length ||
      a[1].excess - b[1].excess ||
      b[1].bestHits - a[1].bestHits ||
      a[1].total - b[1].total
    );
    if (!sorted.length) return null;
    return { shopKey: sorted[0][0], shopName: sorted[0][1].shopName, indices: sorted[0][1].indices, total: sorted[0][1].total };
  };

  const uncovered = new Set(items.map((_, idx) => idx));
  const stops: ShopStop[] = [];
  const chosenPrice = new Map<number, number>();

  const first = pickBestShop(uncovered);
  if (first) {
    stops.push({
      shop: first.shopName,
      items: first.indices.map((idx) => items[idx].name),
      knownTotal: Math.round(first.total * 100) / 100,
    });
    for (const idx of first.indices) {
      uncovered.delete(idx);
      const { byShop } = itemShops[idx];
      const match = [...byShop.values()].find((v) => sameStore(v.shop, first.shopName));
      if (match) chosenPrice.set(idx, match.price);
    }
    const second = pickBestShop(uncovered);
    if (second && second.indices.length > 0) {
      stops.push({
        shop: second.shopName,
        items: second.indices.map((idx) => items[idx].name),
        knownTotal: Math.round(second.total * 100) / 100,
      });
      for (const idx of second.indices) {
        uncovered.delete(idx);
        const { byShop } = itemShops[idx];
        const match = [...byShop.values()].find((v) => sameStore(v.shop, second.shopName));
        if (match) chosenPrice.set(idx, match.price);
      }
    }
  }

  let knownTotal = 0;
  let pricedCount = 0;
  for (let idx = 0; idx < items.length; idx++) {
    const p = chosenPrice.get(idx) ?? (items[idx].best ? costAt(items[idx], items[idx].best!) : null);
    if (p !== null && Number.isFinite(p)) {
      knownTotal += p;
      pricedCount += 1;
    }
  }
  knownTotal = Math.round(knownTotal * 100) / 100;

  return {
    stops,
    coveredCount: stops.reduce((sum, s) => sum + s.items.length, 0),
    totalItems: items.length,
    knownTotal,
    pricedCount,
    unpricedCount: items.length - pricedCount,
  };
}

function line(i: PlanItem, p: ShopPlan, compact = false): string {
  const said: string[] = [];
  const horizon = p.days ?? DEFAULT_DAYS;

  if (i.best) {
    const near = p.near.some((n) => sameStore(n.name, i.best!.shop));
    const each = i.best.unit ? ` لكل ${i.best.unit}` : "";
    const prefix = `${i.best.comparable === false ? "سعره" : "أرخص سعر أعرفه"} ${fmtNum(i.best.price)} ${p.currency}${each} في ${i.best.shop}`;
    const note = i.best.comparable === false ? " (وحدات مختلفة)" : "";
    said.push(`${prefix}${i.best.what ? ` («${i.best.what}»)` : ""}، ${i.best.from}${near ? "، وفيه فرع قريب منك" : ""}${note}`);
  }

  const sameAsBestOwn = Boolean(
    i.best && i.paid && i.best.from.startsWith("من فاتورتك") &&
      i.best.price === i.paid.price && (!i.paid.at || i.best.from.includes(day(i.paid.at))),
  );
  if (!compact && i.paid && !sameAsBestOwn) {
    const staleNote = i.paid.stale ? " (ممكن يكون اتغيّر)" : "";
    said.push(`آخر مرة اتدفع فيه ${fmtNum(i.paid.price)} ${p.currency}${i.paid.at ? ` يوم ${day(i.paid.at)}` : ""}${staleNote}`);
  }

  if (!compact) {
    if (i.qty) {
      if (i.qty.everyDays) {
        const est = i.cycleEstimated ? " (تقدير)" : "";
        said.push(`${fmtQty(i.qty.amount, i.qty.unit)} كل ${fmtDays(i.qty.everyDays)} (${fmtTimes(i.qty.times ?? 1)} في ${fmtDays(horizon)} عشان يفضل طازة${est})`);
      } else {
        const lasts = (i.cycleDays ?? 0) * (i.priceMultiplier ?? 1);
        const cycleNote = lasts
          ? ` (يكفي حوالي ${fmtDays(lasts)}، والمرة الجاية بعد ${fmtDays(lasts)}${i.cycleEstimated ? " — تقدير" : ""})`
          : "";
        said.push(`الكمية ${fmtQty(i.qty.amount, i.qty.unit)}${cycleNote}`);
      }
    } else if (i.qtyUnknown) {
      const cycleNote = i.cycleDays
        ? i.cycleEstimated
          ? ` (تقدير: بيتجاب عادة كل ${fmtDays(i.cycleDays)})`
          : ` (بيتجاب عادة كل ${fmtDays(i.cycleDays)})`
        : "";
      said.push(`الكمية مش معروفة من فواتيرك${cycleNote}`);
    }
  }

  if (!i.best && !i.paid) {
    return `• ${i.name}: سعره مش معروف عندي${said.length ? `. ${said.join(". ")}` : ""}`;
  }
  return `• ${i.name}: ${said.join(". ")}`;
}

function formatSuggestion(s: TripSuggestion, currency: string): string | null {
  const parts: string[] = [];
  if (s.stops.length >= 1) {
    const [first, second] = s.stops;
    if (first.items.length > 1) {
      if (second) {
        parts.push(`لو مشوار واحد: ${first.shop}، فيه ${first.items.length} من ${s.totalItems} (${first.items.join("، ")})، ولو مشوار تاني: ${second.shop} (${second.items.join("، ")}).`);
      } else {
        parts.push(`لو مشوار واحد: ${first.shop}، فيه ${first.items.length} من ${s.totalItems} بأرخص سعر أعرفه (${first.items.join("، ")}).`);
      }
    } else if (second) {
      parts.push(`اقتراح مشوارين: ${first.shop} (${first.items.join("، ")}) و${second.shop} (${second.items.join("، ")}).`);
    } else {
      parts.push(`اقتراح المشوار: ${first.shop} (${first.items.join("، ")}).`);
    }
  }
  if (s.pricedCount > 0) {
    parts.push(`إجمالي الأسعار المعروفة حوالي ${fmtNum(s.knownTotal)} ${currency}${s.unpricedCount > 0 ? ` (${fmtUnpriced(s.unpricedCount)})` : ""}.`);
  } else if (s.totalItems > 1 && s.unpricedCount > 0) {
    parts.push(`الأسعار مش معروفة لـ${s.unpricedCount} أصناف.`);
  }
  return parts.length ? parts.join(" ") : null;
}

/** [telegram]: how this person can send where they are. Always stays under 3000 characters and never drops medicines. */
export function shopPlanText(p: ShopPlan, telegram: boolean): string {
  const all = [...p.low, ...p.listed];
  if (!all.length && !p.medicines.length) {
    const empty = "مفيش حاجة ناقصة عندي: القايمة فاضية ومخزن البيت مفيهوش حاجة خلصت. قولي إيه اللي خلص عندكم، وأنا أرتبه بالأسعار والمحلات.";
    const wait = p.canWait?.length ? `\n\nعلى القايمة بس لسه في البيت ويستنى: ${p.canWait.slice(0, 10).join("، ")}.` : "";
    const bare = p.bare ? "\n\nولو قصدك خطة تانية، تقدر تسألني عن خطة اليوم أو بكرة أو خطة الميزانية." : "";
    return `${empty}${wait}${bare}`;
  }

  // Split clothes/non-food strictly after foods if mixed across low + listed.
  const isNonFood = (i: PlanItem) => (i.bucket ?? itemPriorityBucket(i.name, null, i.cycleDays)) >= 3;
  const lowMain = p.low.filter((i) => !isNonFood(i));
  const listedMain = p.listed.filter((i) => !isNonFood(i));
  const nonFoodTail = [...p.low, ...p.listed].filter(isNonFood);

  const render = (opts: { compact: boolean; includeMore: boolean; includeWait: boolean; maxNear: number }): string => {
    const out: string[] = [];
    if (p.medicines.length) {
      out.push(`الأول الدوا، قرب يخلص أو خلص: ${p.medicines.join("، ")}. ده من الصيدلية ومايتأجلش.`);
    }
    if (p.days && all.length) {
      out.push(`خطة مشتريات لـ${fmtDays(p.days)}:`);
    }
    if (lowMain.length) {
      out.push(["ناقص فعلاً في البيت:", ...lowMain.map((i) => line(i, p, opts.compact))].join("\n"));
    }
    if (listedMain.length) {
      out.push([lowMain.length ? "وعلى القايمة كمان:" : "على القايمة:", ...listedMain.map((i) => line(i, p, opts.compact))].join("\n"));
    }
    if (nonFoodTail.length) {
      out.push([lowMain.length || listedMain.length ? "وحاجات غير غذائية (آخر الأولوية):" : "على القايمة:", ...nonFoodTail.map((i) => line(i, p, opts.compact))].join("\n"));
    }
    if (opts.includeMore && p.more.length) {
      out.push(`وكمان: ${p.more.slice(0, 10).join("، ")}.`);
    }
    if (opts.includeWait && p.canWait?.length) {
      out.push(`على القايمة بس لسه في البيت ويستنى: ${p.canWait.slice(0, 10).join("، ")}.`);
    }

    const suggestion = all.length ? formatSuggestion(planSuggestion(all), p.currency) : null;
    if (suggestion) out.push(suggestion);

    if (all.length) {
      out.push("ملحوظة: توفر الأصناف في المحلات النهارده مش معروف عندي.");
    }

    if (p.near.length && opts.maxNear > 0) {
      const old = p.pointHours !== null && p.pointHours > 14
        ? ` (على آخر مكان أعرفه، من ${p.pointHours < 48 ? "يوم" : fmtDays(Math.round(p.pointHours / 24))})`
        : "";
      out.push([`أقرب محلات ليك${old}:`, ...p.near.slice(0, opts.maxNear).map((n) => `• ${n.name}${far(n.distance_meters)}`)].join("\n"));
    } else if (p.pointHours === null) {
      out.push(telegram
        ? "ومش عارف مكانك، فالأقرب مش معروف عندي. شارك موقعك هنا من علامة المشبك، واسألني تاني."
        : "ومش عارف مكانك، فالأقرب مش معروف عندي. افتح «القريب منك» في التطبيق وحدد مكانك، واسألني تاني.");
    } else if (!p.near.length) {
      out.push("ودورت على محلات حواليك ومالقيتش نتيجة دلوقتي.");
    }

    if (p.bare) {
      out.push("ولو قصدك خطة تانية، تقدر تسألني عن خطة اليوم أو بكرة أو خطة الميزانية.");
    }
    return out.join("\n\n");
  };

  const attempts = [
    { compact: false, includeMore: true, includeWait: true, maxNear: 4 },
    { compact: false, includeMore: false, includeWait: true, maxNear: 4 },
    { compact: false, includeMore: false, includeWait: false, maxNear: 2 },
    { compact: true, includeMore: false, includeWait: false, maxNear: 2 },
    { compact: true, includeMore: false, includeWait: false, maxNear: 0 },
  ];
  let text = "";
  for (const cfg of attempts) {
    text = render(cfg);
    if (text.length <= MAX_TEXT_CHARS) return text;
  }
  return text.slice(0, MAX_TEXT_CHARS - 1).trimEnd() + "…";
}

type Search = (action: string, payload: Record<string, unknown>) => Promise<unknown>;

/** Reports and offers that say where a thing is sold, for the customer's country, currency and city. */
export async function loadWhere(sb: SupabaseClient, userId: string, currency: string, country: string) {
  const [{ data: profile }, { data: reports, error }, { data: deals }] = await Promise.all([
    sb.from("zad_customer_profile").select("city").eq("user_id", userId).maybeSingle(),
    sb.from("zad_crowd_price_index").select("item_name,store_name,price,timestamp,user_id,location")
      .eq("source", "crowdsource").eq("currency", currency).not("store_name", "is", null)
      .gte("timestamp", new Date(Date.now() - WHERE_WINDOW_DAYS * DAY_MS).toISOString())
      .order("timestamp", { ascending: false }).limit(1500),
    /^[A-Z]{2}$/.test(country)
      ? sb.from("zad_deals").select("store,item_name,price,price_before,valid_until,source_kind,source_url")
        .eq("country", country).gt("expires_at", new Date().toISOString()).limit(400)
      : Promise.resolve({ data: [] as WhereDeal[] }),
  ]);
  const rows = (reports ?? []) as WhereReport[];
  return {
    error,
    rows,
    homes: await homeMap(sb, rows.map((r) => r.user_id ?? "")),
    city: (profile as { city?: string | null } | null)?.city ?? null,
    deals: ((deals ?? []) as Array<WhereDeal & { source_kind: string; source_url: string | null }>).filter((d) => acceptStoredDeal(d, new Date())),
  };
}

const NO_PRODUCT = /^(?:ال)?(?:دواء|دوا|علاج)\s/;

interface WebPriceRow {
  name_key: string;
  store?: string | null;
  price_low: number;
  price_high: number;
  sources?: MedicinePrice["sources"];
  found_at: string;
}

function webShopName(r: WebPriceRow): string {
  const store = String(r.store ?? "").replace(/[^\p{L}\p{M}\p{N} .&'-]/gu, "").trim().slice(0, 40);
  if (store) return `${store} أونلاين`;
  const host = URL.parse(r.sources?.[0]?.url ?? "")?.hostname.replace(/^www\./, "");
  return host ? `موقع ${host}` : "";
}

/** Read cached web prices with both `price_low` and `price_high` so range sanity checks work. */
async function loadSavedWebPrices(
  sb: SupabaseClient,
  input: { country: string; currency: string; names: readonly string[]; now: number },
): Promise<Map<string, WebPriceCandidate>> {
  const found = new Map<string, WebPriceCandidate>();
  const country = input.country.toUpperCase();
  if (!/^[A-Z]{2}$/.test(country) || !input.currency) return found;
  const keys = [...new Set(input.names.filter((n) => !NO_PRODUCT.test(n.trim())).map(medicineKey).filter((k) => k.length >= 2))];
  if (!keys.length) return found;
  try {
    const pattern = `^(${keys.map((k) => k.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|")})(\\|.*)?$`;
    const { data } = await sb.from("zad_web_prices")
      .select("name_key,store,price_low,price_high,sources,found_at")
      .eq("country", country).eq("currency", input.currency)
      .gt("found_at", new Date(input.now - WEB_PRICE_TTL_DAYS * DAY_MS).toISOString())
      .filter("name_key", "match", pattern)
      .order("found_at", { ascending: false }).limit(200);
    const rows = (data ?? []) as unknown as WebPriceRow[];
    for (const name of input.names) {
      const key = medicineKey(name);
      if (!keys.includes(key)) continue;
      const r = rows.find((x) => x.name_key.split("|")[0] === key);
      const shop = r ? webShopName(r) : "";
      const low = Number(r?.price_low), high = Number(r?.price_high);
      if (r && shop && low > 0 && high >= low) {
        found.set(name, { shop, low, high, at: r.found_at });
      }
    }
  } catch { /* unreadable cache leaves web price unknown */ }
  return found;
}

export async function loadShopPlan(
  sb: SupabaseClient,
  userId: string,
  search: Search,
  now = Date.now(),
  opts?: ShopPlanOptions,
): Promise<ShopPlan> {
  const days = normalizePlanDays(opts?.days);
  const bare = opts?.bare === true;
  const familyId = await householdFamilyId(sb, userId), mine = householdFilter(userId, familyId);
  const [user, list, pantry, meds, occasional, verdictFn, paid] = await Promise.all([
    sb.from("zad_users").select("country,currency,travel_country,travel_since,last_lat,last_lon,last_location_at").eq("id", userId).maybeSingle(),
    sb.from("zad_shopping_list").select("item_name").or(mine).eq("is_purchased", false).limit(100),
    sb.from("zad_inventory").select("item_name,quantity,low_stock_threshold,category,restock_mode,restock_cycle_days,created_at").or(mine).limit(500),
    sb.from("zad_pharmacy_items").select("name,remaining_quantity,daily_dose_count,units_per_dose").eq("user_id", userId).limit(100),
    sb.rpc("zad_occasional_items", { p_user: userId }),
    loadRestockVerdicts(sb, userId, familyId, now),
    loadPaidRows(sb, userId, now),
  ]);
  const failed = user.error ?? list.error ?? pantry.error;
  if (failed) throw failed;

  const me = (user.data ?? {}) as {
    country?: string | null; currency?: string | null; travel_country?: string | null; travel_since?: string | null;
    last_lat?: number | null; last_lon?: number | null; last_location_at?: string | null;
  };
  const currency = me.currency ?? "", country = dealCountry(me, now);
  const listedNames = ((list.data ?? []) as Array<{ item_name: string | null }>).map((r) => r.item_name?.trim() ?? "").filter(Boolean);
  const selected = buildPlanItems(
    (pantry.data ?? []) as JudgedRow[],
    listedNames,
    Array.isArray(occasional.data) ? occasional.data as string[] : [],
    verdictFn,
    days,
  );
  const entries = [...selected.low, ...selected.listed];
  const names = entries.map((e) => e.name);

  const hours = (now - Date.parse(me.last_location_at ?? "")) / 3_600_000;
  const known = !!me.last_lat && !!me.last_lon && hours >= 0 && hours <= NEARBY_POINT_MAX_AGE_DAYS * 24;
  const [where, savedWeb, pois] = await Promise.all([
    loadWhere(sb, userId, currency, country),
    loadSavedWebPrices(sb, { country, currency, names, now }),
    known ? search("nearby_pois", { lat: me.last_lat, lon: me.last_lon, tag: "supermarket", radius_meters: 3000, waiting: true }) : null,
  ]);

  const ownRefs = new Map<string, number | null>();
  const items = entries.map((entry): PlanItem => {
    const w = whereToBuy(entry.name, where.rows, where.deals, now, where.homes, where.city);
    const ownShops = ownShopPrices(paid, entry.name, currency);
    const before = paidBefore(paid, entry.name, 0, currency);
    const priced = pickBestPrice({ ownShops, before, where: w, web: savedWeb.get(entry.name) ?? null, now });
    ownRefs.set(entry.name, priced.ownRef);
    const usual = usualBuy(paid, entry.name);
    const qtyInfo = computeItemQty(usual, days, entry.cycleDays, entry.fresh);
    return {
      name: entry.name,
      best: priced.best,
      offers: priced.offers,
      paid: priced.paid,
      cycleDays: entry.cycleDays,
      cycleEstimated: entry.cycleEstimated,
      fresh: entry.fresh,
      qty: qtyInfo.qty,
      qtyUnknown: qtyInfo.qtyUnknown,
      priceMultiplier: qtyInfo.priceMultiplier,
      bucket: entry.bucket,
    };
  });

  // The customer is waiting: three searches at most, and none is waited for beyond ten seconds.
  await Promise.race([
    new Promise((done) => setTimeout(done, 10_000)),
    Promise.all(items.filter((i) => !i.best).slice(0, 3).map(async (i) => {
      const found = await webPrice(sb, {
        item: i.name, country, currency: currency || null, now, search: (p) => search("estimate_price", p),
      }).catch(() => null);
      const host = found && URL.parse(found.sources?.[0]?.url ?? "")?.hostname.replace(/^www\./, "");
      if (found && host && found.currency === currency && validWebPrice(found.low, found.high, ownRefs.get(i.name))) {
        const offer: PlanOffer = { shop: found.store ?? `موقع ${host}`, price: found.high, from: "من بحث النت دلوقتي", comparable: true };
        i.best = offer;
        i.offers = [offer];
      }
    })),
  ]);

  const near = ((pois as { stores?: NearShop[] } | null)?.stores ?? []).filter((s) => s?.name && Number.isFinite(s.distance_meters));
  return {
    medicines: ((meds.data ?? []) as Array<MedicineRow & { name: string }>).filter(medicineLow).map((m) => m.name.trim()),
    low: items.slice(0, selected.low.length),
    listed: items.slice(selected.low.length),
    more: selected.more,
    canWait: selected.canWait,
    currency,
    near: near.sort((a, b) => a.distance_meters - b.distance_meters),
    pointHours: known ? hours : null,
    days,
    bare,
  };
}

/** The one builder of the whole-list answer, for the fast path and the shopping_report tool. */
export async function shopReport(
  sb: SupabaseClient,
  userId: string,
  search: Search,
  telegram: boolean,
  opts?: ShopPlanOptions,
): Promise<{ text: string; names: string[] }> {
  const shop = await loadShopPlan(sb, userId, search, Date.now(), opts);
  const names = [
    ...shop.medicines, ...shop.more, ...(shop.canWait ?? []), ...shop.near.map((n) => n.name),
    ...[...shop.low, ...shop.listed].flatMap((i) => [i.name, i.best?.shop ?? "", i.paid?.shop ?? "", ...(i.offers ?? []).map((o) => o.shop)]),
  ].filter(Boolean);
  return { text: shopPlanText(shop, telegram), names };
}
