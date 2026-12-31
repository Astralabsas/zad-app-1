// «أشتري إيه ومنين وإيه الأرخص؟»: the whole list in one answer, from the tables, before the model. There was one tool per
// item, another for the shops and none for the list, so the free model answered in general words.
//
// Pantry and shopping list are judged together by the same restock judge; prices come with their shop, source and date,
// or «مش معروف». Quantities come only from receipts (never invented), and stock availability today is never claimed.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { moneyIn } from "../_shared/arabicText.ts";
import { acceptStoredDeal } from "../_shared/dealFreshness.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { dueAfterDays, isBasic, priorCycleDays, type RestockVerdict, words } from "../_shared/restockCycle.ts";
import { homeMap } from "./crowdFloor.ts";
import { normalizeItemName, productFamilyOf } from "./lowStock.ts";
import { identifyProduct } from "../_shared/productKind.ts";
import { medicineKey, type MedicinePrice } from "./medicinePrice.ts";
import { medicineLow, type MedicineRow } from "./medicineStock.ts";
import {
  canonicalUnit,
  loadPaidRows,
  dropUnweighed,
  type OwnShopPrice,
  ownShopPrices,
  type PaidBefore,
  paidBefore,
  type PaidRow,
  unweighedPaid,
  type UsualBuy,
  usualBuy,
} from "./ownPurchasePrice.ts";
import { buysAgain, type JudgedRow, loadRestockVerdicts } from "./restockJudge.ts";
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
  /** Other bread kinds that this one line stands for. */
  alts?: string[];
  /** Stock is zero, stocked but due by its cycle, or only written on the list. */
  state?: ItemState;
  /** A receipt amount for an unknown weight: never a unit price, never in a total. */
  lump?: { price: number; at: string | null } | null;
  /** What this home paid last, in the same currency. */
  paid?: { price: number; at: string | null; unit?: string | null; stale?: boolean; shop?: string | null; /** The receipt's own name, when it is another one. */ what?: string } | null;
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

export type ItemState = "out" | "due" | "listed";
export interface PlanCounts { out: number; due: number; listed: number }

export interface NearShop { name: string; distance_meters: number }

export interface ShopPlan {
  medicines: string[];
  low: PlanItem[];
  listed: PlanItem[];
  /** Things past the limit, by name only. */
  more: string[];
  counts?: PlanCounts;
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
  /** Prices are still being looked up after this reply. */
  searching?: boolean;
}

export interface ShopPlanOptions {
  days?: number | null;
  bare?: boolean;
  /** How long the reply waits for price searches. */
  waitMs?: number;
}

export interface SelectedPlanEntry {
  name: string;
  alts?: string[];
  state: ItemState;
  source: "low" | "listed";
  category?: string | null;
  cycleDays: number | null;
  cycleEstimated: boolean;
  fresh: boolean;
  essential: boolean;
  bucket: number;
  times?: number;
}

export interface BuiltPlanSelection {
  low: SelectedPlanEntry[];
  listed: SelectedPlanEntry[];
  more: string[];
  canWait: string[];
  counts: PlanCounts;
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

const MAX_ITEMS = 20;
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

const FRESH_RE = words(
  "عيش|خبز|صامولي|فينو|توست|لبن|حليب|زبادي|رايب|روب|طماطم|خيار|بطاطس|بصل|خس|جزر|فلفل|كوسه|جرجير|بقدونس|ملوخيه|سبانخ|باذنجان|كوسا|فاصوليا خضرا|موز|برتقال|يوسفي|تفاح|عنب|فراوله|مانجو|بطيخ|كمثري|خوخ|جوافه|فاكه|خضار|فواكه|فراخ|دجاج|لحم|لحمه|سمك|جمبري|كفته|بانيه|كبده|سجق|بيض|bread|milk|yogh?urt|vegetable|fruit|chicken|meat|fish|egg",
);
// identifyProduct doesn't know these as bread.
const OTHER_BREAD = words("خبز|فينو|توست|صامولي");
const FRESH_CAT_RE = /(?:البان|خضار|فواكه|لحوم|دواجن|مخبوزات|اسماك)/;

const CASHIER_BAG_RE = /(?:كيس بلاستيك|اكياس بلاستيك|شنط بلاستيك|شنطه كاشير|اكياس كاشير)/;

/** Price-tag words that came in with the medicine's name from a photo. */
export const shownMedicine = (name: string) =>
  name.replace(/[\s(\[-]*(?:ال)?سعر\s+(?:ال)?(?:جديد|قديم)[\s)\]]*/g, " ").replace(/\s+/g, " ").trim() || name.trim();

const day = (iso: string | null | undefined) => iso ? iso.slice(0, 10) : "";
/** The map answers 0 when it did not measure. */
const far = (m: number) => m <= 0 ? "" : m >= 1000 ? `، حوالي ${(m / 1000).toFixed(1)} كم` : `، حوالي ${Math.max(50, Math.round(m / 50) * 50)} متر`;
const fmtNum = (n: number) => Number.isInteger(n) ? String(n) : String(Math.round(n * 100) / 100);
const fmtDays = (d: number) => d === 1 ? "يوم" : d === 2 ? "يومين" : d >= 3 && d <= 10 ? `${d} أيام` : `${d} يوم`;

export function normalizePlanDays(days?: number | null): number {
  if (typeof days !== "number" || !Number.isFinite(days) || days < 1) return DEFAULT_DAYS;
  return Math.min(MAX_DAYS, Math.max(1, Math.round(days)));
}

export function isFreshFood(name: string, category?: string | null, cycleDays?: number | null): boolean {
  const n = norm(name), c = norm(category ?? "");
  if (CLOTHES_NON_FOOD_RE.test(n) || CLOTHES_CAT_RE.test(c) || HOUSEHOLD_RE.test(n) || HOUSEHOLD_CAT_RE.test(c)) return false;
  return FRESH_RE.test(n) || /^(?:ال)?بلدي$/.test(n) || FRESH_CAT_RE.test(c) || (cycleDays !== null && cycleDays !== undefined && cycleDays <= 5);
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
  opts: { asked?: readonly string[]; milkIsOne?: boolean } = {},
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
    times: number;
    again: boolean;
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
      prev.times = Math.max(prev.times, v.times ?? 0);
      prev.again = prev.again || buysAgain(row, v);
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
        times: v.times ?? 0,
        again: buysAgain(row, v),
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
        state: !g.hasStock ? "out" : g.neededFromPantry ? "due" : "listed",
        category: g.category,
        cycleDays: cycle,
        cycleEstimated: !g.hasHistory,
        fresh: isFreshFood(name, g.category, cycle),
        essential: g.essential,
        times: g.times,
        bucket: itemPriorityBucket(name, g.category, cycle),
      });
    } else {
      seenBuy.add(key);
      const cycle = priorCycleDays(name);
      buyCandidates.push({
        name,
        source: "listed",
        state: "listed",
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
    if (g.allOccasional || !g.neededFromPantry || !g.again) continue;
    seenBuy.add(g.key);
    const cycle = g.cycleDays ?? priorCycleDays(g.name, g.category);
    buyCandidates.push({
      name: g.name,
      source: "low",
      state: g.hasStock ? "due" : "out",
      category: g.category,
      cycleDays: cycle,
      cycleEstimated: !g.hasHistory,
      fresh: isFreshFood(g.name, g.category, cycle),
      essential: g.essential,
      times: g.times,
      bucket: itemPriorityBucket(g.name, g.category, cycle),
    });
  }

  // احتياج واحد في سطر واحد: أنواع العيش اللي مالهاش معدل لوحدها، و«لبن» و«حليب» في مصر.
  const need = (e: SelectedPlanEntry) =>
    opts.milkIsOne && /^(?:لبن|حليب)$/.test(norm(e.name)) ? "milk"
      : e.cycleEstimated && (identifyProduct(e.name).type === "عيش" || OTHER_BREAD.test(norm(e.name))) ? "bread" : null;
  const ordered: SelectedPlanEntry[] = [];
  const heads = new Map<string, SelectedPlanEntry>();
  for (const e of orderPlanItems(buyCandidates)) {
    const k = need(e), head = k ? heads.get(k) : undefined;
    if (!head) {
      ordered.push(e);
      if (k) heads.set(k, e);
      continue;
    }
    (head.alts ??= []).push(e.name);
    if (e.state === "out") head.state = "out";
    head.times = Math.max(head.times ?? 0, e.times ?? 0);
  }
  // Too many for a line each: first what this home keeps buying, its basics and what a person asked for. Clothes last.
  const asked = new Set((opts.asked ?? []).map((n) => familyKey(n.trim())));
  const weight = (e: SelectedPlanEntry) =>
    (e.bucket >= 3 ? -100 : 0) + Math.min(e.times ?? 0, 6) * 10 + (asked.has(familyKey(e.name)) ? 25 : 0) + (isBasic(e.name) ? 30 : 0) +
    (e.essential ? 15 : 0) + (e.state === "out" ? 8 : e.state === "listed" ? 6 : 0);
  const chosen = new Set([...ordered].sort((a, b) => weight(b) - weight(a)).slice(0, MAX_ITEMS));
  const kept = ordered.filter((e) => chosen.has(e));
  const count = (state: ItemState) => ordered.filter((e) => e.state === state).length;
  return {
    low: kept.filter((e) => e.source === "low"),
    listed: kept.filter((e) => e.source === "listed"),
    more: ordered.filter((e) => !chosen.has(e)).map((e) => e.name),
    canWait,
    counts: { out: count("out"), due: count("due"), listed: count("listed") },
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
  // اللي بيتعد بيتجاب صحيح، والوزن واللتر لأقرب ربع.
  const whole = (n: number) =>
    MEASURED.test(usual.unit?.trim() ?? "") ? Math.max(0.25, Math.round(n * 4) / 4) : Math.ceil(n - 1e-9);
  if (fresh && cycleDays && cycleDays > 0 && trips > 1) {
    return {
      qty: { amount: whole(usual.quantity), unit: usual.unit, everyDays: cycleDays, times: trips },
      qtyUnknown: false,
      priceMultiplier: trips,
    };
  }
  return {
    qty: { amount: whole(usual.quantity * trips), unit: usual.unit },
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
  const paidUnit = before ? (before.unit ?? null) : (latestOwn?.unit ?? null);
  const paid: PlanItem["paid"] = paidPrice !== null
    ? {
      price: paidPrice,
      at: paidAt,
      ...(paidUnit ? { unit: paidUnit } : {}),
      ...(isStaleDate(paidAt, now) ? { stale: true } : {}),
      ...(latestOwn?.shop ? { shop: latestOwn.shop } : {}),
    }
    : null;

  return { best, offers, paid, ownRef };
}

const MEASURED = /^(?:كيلو.*|كجم|كغ|kgs?|جم|جرام|غرام|غ|g|gm|gr|grams?|مل|ملل|مللي|ملليلتر|ml|لتر|ليتر|l|liters?|litres?)$/i;
const WEIGHED_SMALL = /^(?:g|gm|gr|gram|grams|ml|جم|جرام|غرام|غ|مل|ملل|مللي|ملليلتر)$/i;

/**
 * What this item costs over the plan at [o]. A receipt price is per unit, so the whole amount counts. An offer or a web
 * price is for one pack: 500 g is one pack, 2 kg or 2 boxes are two.
 */
function costAt(item: PlanItem, o: PlanOffer): number {
  const trips = item.priceMultiplier ?? 1;
  const total = item.qty ? item.qty.amount * (item.qty.everyDays ? item.qty.times ?? 1 : 1) : trips;
  const unit = item.qty?.unit?.trim() ?? "";
  const perPack = !o.from.startsWith("من فاتورتك") && (WEIGHED_SMALL.test(unit) || (MEASURED.test(unit) && (item.qty?.amount ?? 0) < 1));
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

/** [one, two, 3-10, 11+, feminine] */
const UNITS: ReadonlyArray<readonly [string, string, string, boolean]> = [
  ["قطعة", "قطعتين", "قطع", true], ["علبة", "علبتين", "علب", true], ["كيس", "كيسين", "أكياس", false],
  ["زجاجة", "زجاجتين", "زجاجات", true], ["ازازة", "ازازتين", "ازايز", true], ["رغيف", "رغيفين", "أرغفة", false],
  ["عبوة", "عبوتين", "عبوات", true], ["باكت", "باكتين", "باكتات", false], ["كرتونة", "كرتونتين", "كراتين", true],
  ["برطمان", "برطمانين", "برطمانات", false], ["طبق", "طبقين", "أطباق", false],
];
const KILO = /^(?:كيلو.*|كجم|كغ|kgs?)$/i;
const LITRE = /^(?:لتر|ليتر|l|liters?|litres?)$/i;
const PIECE = /^(?:قطعه|قطعة|pcs?|pieces?|ea)$/i;

function unitForms(unit: string | null | undefined) {
  const u = unit?.trim() ?? "";
  if (PIECE.test(u)) return UNITS[0];
  return UNITS.find((f) => norm(f[0]) === norm(u)) ?? null;
}

function qtyText(amount: number, unit: string | null): string {
  const n = fmtNum(amount), f = unitForms(unit);
  if (f) {
    const [one, two, few, fem] = f;
    return amount === 1 ? `${one} ${fem ? "واحدة" : "واحد"}` : amount === 2 ? two : amount >= 3 && amount <= 10 ? `${n} ${few}` : `${n} ${one}`;
  }
  if (!unit) return amount === 1 ? "واحدة" : amount === 2 ? "اتنين" : n;
  return KILO.test(unit) ? (amount === 1 ? "كيلو" : `${n} كيلو`) : `${n} ${unit}`;
}

/** «العلبة بـ45»; one counted thing is just «بـ45». */
function priceText(o: PlanOffer, qty: PlanQty | null | undefined): string {
  const price = `بـ${fmtNum(o.price)}`;
  const f = unitForms(o.unit);
  if (o.unit && KILO.test(o.unit)) return `الكيلو ${price}`;
  if (o.unit && LITRE.test(o.unit)) return `اللتر ${price}`;
  if (f) return qty?.amount === 1 ? price : `ال${f[0]} ${price}`;
  if (o.unit) return `${price} لكل ${o.unit}`;
  return qty && !qty.unit && qty.amount > 1 ? `الواحدة ${price}` : price;
}

const shortDay = (s: string) => s.replace(/(\d{4})-(\d\d)-(\d\d)/g, (_, _y, m, d) => `${Number(d)}/${Number(m)}`);

const sourceText = (from: string) =>
  shortDay(from).replace("من فاتورتك يوم ", "فاتورتك ").replace(" (ممكن يكون اتغيّر)", "، ممكن يكون اتغيّر");

/** The cheapest way to buy [item] at [shop]. */
function offerAt(item: PlanItem, shop: string): PlanOffer | null {
  const list = item.offers?.length ? item.offers : item.best ? [item.best] : [];
  return list.filter((o) => sameStore(o.shop, shop)).sort((a, b) => costAt(item, a) - costAt(item, b))[0] ?? null;
}

/** At least 10% cheaper in another shop, and priced the same way. */
function cheaperElsewhere(item: PlanItem, at: PlanOffer): PlanOffer | null {
  const unitOf = (u?: string | null) => {
    const s = u?.trim() ?? "";
    if (!s) return "";
    if (KILO.test(s)) return "kg";
    if (LITRE.test(s)) return "l";
    return canonicalUnit(s);
  };
  const atUnit = unitOf(at.unit);
  if (at.comparable === false || !atUnit) return null;
  return (item.offers ?? []).filter((o) =>
    o.comparable !== false && !sameStore(o.shop, at.shop) && o.price <= at.price * 0.9 && unitOf(o.unit) === atUnit
  ).sort((a, b) => a.price - b.price)[0] ?? null;
}

const itemName = (i: PlanItem) => i.alts?.length ? `${i.name} (أو ${i.alts.join("، ")})` : i.name;

function itemLine(i: PlanItem, at: PlanOffer | null, money: (n: number) => string, compact: boolean): string {
  const said: string[] = [];
  if (i.qty) {
    const every = i.qty.everyDays ? ` كل ${fmtDays(i.qty.everyDays)}${i.cycleEstimated ? " (تقدير)" : ""}` : "";
    said.push(`${qtyText(i.qty.amount, i.qty.unit)}${every}`);
  } else if (i.qtyUnknown) {
    said.push("الكمية مش معروفة من فواتيرك");
  }
  if (at) {
    const what = at.what ? ` («${at.what}»)` : "";
    const unlike = at.comparable === false ? "، وحدات مختلفة" : "";
    said.push(`${priceText(at, i.qty)}${what} (${sourceText(at.from)}${unlike})`);
    const other = compact ? null : cheaperElsewhere(i, at);
    if (other) said.push(`وأرخص في ${other.shop} بـ${fmtNum(other.price)} (${sourceText(other.from)})`);
  } else {
    const last = i.lump ?? i.paid;
    if (last) {
      const when = last.at ? ` يوم ${shortDay(day(last.at))}` : "";
      const per = i.paid?.unit && KILO.test(i.paid.unit) ? " للكيلو" : "";
      said.push(
        i.lump
          ? `آخر مرة دفعت ${money(last.price)} من غير وزن في الفاتورة${when}`
          : `آخر مرة اتدفع ${i.paid?.what ? `في «${i.paid.what}»` : "فيه"} ${money(last.price)}${per}${when}${i.paid?.stale ? " (ممكن يكون اتغيّر)" : ""}`,
      );
    }
  }
  return `• ${itemName(i)}${said.length ? `: ${said.join("، ")}` : ""}`;
}

const SITE = "موقع ";
const onSite = (shop: string) => shop.startsWith(SITE);
/** How long one price search may take before it is given up. */
export const PRICE_SEARCH_MS = 45_000;

/** [telegram]: how this person can send where they are. Always stays under 3000 characters and never drops medicines. */
export function shopPlanText(p: ShopPlan, telegram: boolean): string {
  const all = [...p.low, ...p.listed];
  if (!all.length && !p.medicines.length) {
    const empty = "مفيش حاجة ناقصة عندي: القايمة فاضية ومخزن البيت مفيهوش حاجة خلصت. قولي إيه اللي خلص عندكم، وأنا أرتبه بالأسعار والمحلات.";
    const wait = p.canWait?.length ? `\n\nعلى القايمة بس لسه في البيت ويستنى: ${p.canWait.join("، ")}.` : "";
    const bare = p.bare ? "\n\nولو قصدك خطة تانية، تقدر تسألني عن خطة اليوم أو بكرة أو خطة الميزانية." : "";
    return `${empty}${wait}${bare}`;
  }

  const money = moneyIn(p.currency);
  const isNear = (shop: string) => p.near.some((n) => sameStore(n.name, shop));
  // المحل أو المحلين المقترحين الأول، وبعدهم أي محل تاني للي مش عندهم.
  const stops = planSuggestion(all).stops.map((s) => s.shop);
  const shopOf = (i: PlanItem) => stops.find((s) => offerAt(i, s)) ?? i.best?.shop ?? null;
  const placed = all.map((item) => {
    const shop = shopOf(item);
    return { item, shop, at: shop ? offerAt(item, shop) : null };
  });
  const priced = placed.filter((x) => x.at);
  const total = priced.reduce((sum, x) => sum + costAt(x.item, x.at!), 0);
  const states = p.counts ?? {
    out: all.filter((i) => i.state === "out").length,
    due: all.filter((i) => i.state === "due").length,
    listed: all.filter((i) => i.state === "listed").length,
  };
  const count = all.length + p.more.length;
  const things = (n: number) => n === 1 ? "صنف واحد" : n === 2 ? "صنفين" : n <= 10 ? `${n} أصناف` : `${n} صنف`;
  const parts = [
    states.out ? `${states.out === 1 ? "واحد خلص" : `${states.out} خلصوا`}` : "",
    states.due ? `${states.due === 1 ? "واحد قرب يخلص" : `${states.due} قربوا يخلصوا`} على حسب معدل شراكم` : "",
    states.listed ? `${states.listed === 1 ? "واحد" : states.listed} على القايمة` : "",
  ].filter(Boolean);
  const head = (p.more.length
    ? `أهم ${things(all.length)} للبيت لـ${fmtDays(p.days ?? DEFAULT_DAYS)}، من ${things(count)} ناقصين أو على القايمة.`
    : `مشتريات البيت لـ${fmtDays(p.days ?? DEFAULT_DAYS)}: ${things(count)}${parts.length ? `، ${parts.join(" و")}` : ""}.`) +
    (priced.length ? ` المعروف سعره ${priced.length}، بحوالي ${money(Math.round(total))}.` : "");

  const render = (shown: number, compact: boolean, maxNear: number): string => {
    const out: string[] = [];
    if (all.length) out.push(head);
    if (p.medicines.length) {
      out.push(`الأول الدوا، قرب يخلص أو خلص: ${p.medicines.join("، ")}. ده من الصيدلية ومايتأجلش.`);
    }
    const detailed = placed.slice(0, shown);
    const shops = [...new Set([...stops, ...detailed.flatMap((x) => x.shop ? [x.shop] : [])])];
    for (const shop of shops) {
      const here = detailed.filter((x) => x.shop === shop);
      if (!here.length || onSite(shop)) continue;
      const sum = here.reduce((s, x) => s + costAt(x.item, x.at!), 0);
      out.push([
        `من ${shop}${isNear(shop) ? " (فيه فرع قريب منك)" : ""}، حوالي ${money(Math.round(sum))}:`,
        ...here.map((x) => itemLine(x.item, x.at, money, compact)),
      ].join("\n"));
    }
    // A site is where the price was read, not a shop to go to.
    const web = detailed.filter((x) => x.shop && onSite(x.shop));
    if (web.length) {
      const sites = [...new Set(web.map((x) => x.shop!.slice(SITE.length)))].join("، ");
      out.push([`سعر تقريبي من النت (${sites})، من أي محل قريب:`, ...web.map((x) => itemLine(x.item, x.at, money, compact))].join("\n"));
    }
    const unknown = detailed.filter((x) => !x.shop);
    if (unknown.length) out.push(["مش عارف سعرهم:", ...unknown.map((x) => itemLine(x.item, null, money, compact))].join("\n"));
    const rest = [...placed.slice(shown).map((x) => itemName(x.item)), ...p.more];
    if (rest.length <= 8) {
      if (rest.length) out.push(`وكمان: ${rest.join("، ")}.`);
    } else {
      const kinds = ["طازة", "بقالة وخزين", "نضافة وعناية", "حاجات تانية"].map((title, b) =>
        [title, rest.filter((n) => itemPriorityBucket(n, null, priorCycleDays(n)) === b)] as const
      ).filter(([, names]) => names.length);
      out.push([`وباقي القايمة (${rest.length}):`, ...kinds.map(([title, names]) => `• ${title}: ${names.join("، ")}`)].join("\n"));
    }
    if (p.searching && unknown.length) out.push("بدوّر على أسعارهم دلوقتي. اسألني تاني بعد دقيقة وهتلاقي اللي لقيته.");
    if (p.canWait?.length) out.push(`لسه في البيت ويستنى: ${p.canWait.join("، ")}.`);
    if (all.length) out.push("توفر الأصناف في المحلات النهارده مش معروف عندي.");

    if (p.near.length) {
      if (maxNear > 0) {
        const old = p.pointHours !== null && p.pointHours > 14
          ? ` (على آخر مكان أعرفه، من ${p.pointHours < 48 ? "يوم" : fmtDays(Math.round(p.pointHours / 24))})`
          : "";
        out.push([`أقرب محلات ليك${old}:`, ...p.near.slice(0, maxNear).map((n) => `• ${n.name}${far(n.distance_meters)}`)].join("\n"));
      }
    } else if (p.pointHours === null) {
      out.push(telegram
        ? "ومش عارف مكانك، فالأقرب مش معروف عندي. شارك موقعك هنا من علامة المشبك، واسألني تاني."
        : "ومش عارف مكانك، فالأقرب مش معروف عندي. افتح «القريب منك» في التطبيق وحدد مكانك، واسألني تاني.");
    } else {
      out.push("ودورت على محلات حواليك ومالقيتش نتيجة دلوقتي.");
    }

    if (p.bare) {
      out.push("ولو قصدك خطة تانية، تقدر تسألني عن خطة اليوم أو بكرة أو خطة الميزانية.");
    }
    return out.join("\n\n");
  };

  let shown = placed.length;
  let text = render(shown, false, 4);
  if (text.length > MAX_TEXT_CHARS) text = render(shown, true, 2);
  // Still too long: the last items go by name only, none is dropped.
  while (text.length > MAX_TEXT_CHARS && shown > 0) text = render(--shown, true, 0);
  return text.length <= MAX_TEXT_CHARS ? text : text.slice(0, MAX_TEXT_CHARS - 1).trimEnd() + "…";
}

type Search = (action: string, payload: Record<string, unknown>) => Promise<unknown>;

/** Reports and offers that say where a thing is sold, for the customer's country, currency and city. */
export async function loadWhere(sb: SupabaseClient, userId: string, currency: string, country: string) {
  const cur = currency.trim().toUpperCase();
  const [{ data: profile }, { data: reports, error }, { data: deals }] = await Promise.all([
    sb.from("zad_customer_profile").select("city").eq("user_id", userId).maybeSingle(),
    sb.from("zad_crowd_price_index").select("item_name,store_name,price,timestamp,user_id,location")
      .eq("source", "crowdsource").eq("currency", currency).not("store_name", "is", null)
      .gte("timestamp", new Date(Date.now() - WHERE_WINDOW_DAYS * DAY_MS).toISOString())
      .order("timestamp", { ascending: false }).limit(1500),
    cur && /^[A-Z]{2}$/.test(country)
      ? sb.from("zad_deals").select("store,item_name,price,price_before,valid_until,source_kind,source_url")
        .eq("country", country).eq("currency", cur).gt("expires_at", new Date().toISOString()).limit(400)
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
  return host ? `${SITE}${host}` : "";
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
    sb.from("zad_shopping_list").select("item_name,priority").or(mine).eq("is_purchased", false).order("created_at", { ascending: false }).limit(300),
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
  const lines = (list.data ?? []) as Array<{ item_name: string | null; priority?: string | null }>;
  const listedNames = lines.map((r) => r.item_name?.trim() ?? "").filter(Boolean);
  // The nightly run writes its own lines as medium.
  const asked = lines.filter((r) => r.priority === "high").map((r) => r.item_name ?? "");
  const selected = buildPlanItems(
    (pantry.data ?? []) as JudgedRow[],
    listedNames,
    Array.isArray(occasional.data) ? occasional.data as string[] : [],
    verdictFn,
    days,
    { asked, milkIsOne: country === "EG" },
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
    const before = paidBefore(dropUnweighed(paid), entry.name, 0, currency);
    const priced = pickBestPrice({ ownShops, before, where: w, web: savedWeb.get(entry.name) ?? null, now });
    ownRefs.set(entry.name, priced.ownRef);
    const usual = usualBuy(paid, entry.name);
    const qtyInfo = computeItemQty(usual, days, entry.cycleDays, entry.fresh);
    return {
      name: entry.name,
      alts: entry.alts,
      state: entry.state,
      lump: ownShops.length || before ? null : unweighedPaid(paid, entry.name, currency),
      best: priced.best,
      offers: priced.offers,
      paid: priced.paid && before && normalizeItemName(before.name) !== normalizeItemName(entry.name) ? { ...priced.paid, what: before.name } : priced.paid,
      cycleDays: entry.cycleDays,
      cycleEstimated: entry.cycleEstimated,
      fresh: entry.fresh,
      qty: qtyInfo.qty,
      qtyUnknown: qtyInfo.qtyUnknown,
      priceMultiplier: qtyInfo.priceMultiplier,
      bucket: entry.bucket,
    };
  });

  // The customer waits ten seconds at most. A search takes about 27 (measured 2026-12-31): it goes on after the reply and
  // saves the price, so the next ask in this country has it.
  let searching = false;
  const searches = Promise.all(items.filter((i) => !i.best).slice(0, 6).map(async (i) => {
      const found = await webPrice(sb, {
        item: i.name, country, currency: currency || null, now, search: (p) => search("estimate_price", p),
      }).catch(() => null);
      const host = found && URL.parse(found.sources?.[0]?.url ?? "")?.hostname.replace(/^www\./, "");
      if (found && host && found.currency === currency && validWebPrice(found.low, found.high, ownRefs.get(i.name))) {
        const offer: PlanOffer = { shop: found.store ?? `${SITE}${host}`, price: found.high, from: "من بحث النت دلوقتي", comparable: true };
        i.best = offer;
        i.offers = [offer];
      }
  }));
  const runtime = (globalThis as { EdgeRuntime?: { waitUntil?: (p: Promise<unknown>) => void } }).EdgeRuntime;
  runtime?.waitUntil?.(searches);
  let timer: ReturnType<typeof setTimeout> | undefined;
  await Promise.race([searches, new Promise<void>((done) => timer = setTimeout(() => (searching = true, done()), opts?.waitMs ?? 10_000))]);
  clearTimeout(timer);

  const near = ((pois as { stores?: NearShop[] } | null)?.stores ?? []).filter((s) => s?.name && Number.isFinite(s.distance_meters));
  return {
    medicines: ((meds.data ?? []) as Array<MedicineRow & { name: string }>).filter(medicineLow).map((m) => shownMedicine(m.name)),
    low: items.slice(0, selected.low.length),
    listed: items.slice(selected.low.length),
    more: selected.more,
    counts: selected.counts,
    canWait: selected.canWait,
    currency,
    near: near.sort((a, b) => a.distance_meters - b.distance_meters),
    pointHours: known ? hours : null,
    days,
    bare,
    searching,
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
    ...shop.medicines, ...shop.more, ...[...shop.low, ...shop.listed].flatMap((i) => i.alts ?? []), ...(shop.canWait ?? []), ...shop.near.map((n) => n.name),
    ...[...shop.low, ...shop.listed].flatMap((i) => [i.name, i.best?.shop ?? "", i.paid?.shop ?? "", ...(i.offers ?? []).map((o) => o.shop)]),
  ].filter(Boolean);
  return { text: shopPlanText(shop, telegram), names };
}

/** Goes to the model with the report. */
export const SHOP_REPORT_NOTE =
  "لو العميل بيكتب عربي، التقرير ده بيوصله كامل بعد ردك: ماتعيدش منه حاجة، ورد على باقي كلامه بس. لو بيكتب إنجليزي أو تركي احكيه بلغته.";

/** The report under the model's reply. A reply that retells the list (two names or more) gives way to [done], what was saved this turn. */
export function withShopReport(reply: string, report: string, names: readonly string[], done: string): string {
  const retold = new Set(names.filter((n) => n.trim().length > 2 && reply.includes(n.trim()))).size > 1;
  return [retold ? done : reply.trim(), report].filter(Boolean).join("\n\n");
}
