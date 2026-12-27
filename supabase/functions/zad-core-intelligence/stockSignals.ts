// E15: action=stock_signals — أرقام السيرفر اللي كانت بتتحسب ومابتظهرش، في شاشة واحدة بمصدر لكل رقم:
//   stock       : «قرب يخلص / لسه موجود / خلص» من دورة الشرا (restockCycle.ts)، ومعاها ضروري ولا عادي (isEssential).
//   medicine    : الدوا بالجرعة والمدة (medicineRunOut.ts): الرصيد ÷ (جرعات اليوم × وحدات الجرعة). الدوا «عند الطلب» من غير جدول
//                 مابيتوقعش (بنقول كده) بدل ما نخمّن بمعدل عام.
//   trends      : قفزات الجمهور المجمّعة (zad_trend_surges، حد ٥ بيوت).
//   audience    : احتمال توفر الأصناف الناقصة في المحلات من ملاحظات الجمهور (restockAvailability.ts).
//   price_rises : ارتفاع سعر الصنف في آخر ١٤ يوم مقابل ١٥–٦٠ يوم قبلها من price_index (٣ ملاحظات على الأقل في كل جهة).
//   bills       : فاتورة المرفق الشهر ده (أو اللي فات) مقابل نفس الشهر السنة اللي فاتت. نموذج المواسم (ZAD_SEASONAL_BILLS) مقفول، فمفيش
//                 «المتوقع»: أرقام فعلية بس، ولو مفيش سنة فاتتة بنقول كده.
//   suggestions : أنهي اقتراحات «ضيفه للقايمة» تتعرض النهارده، بميزانية الانتباه (attentionBudget.ts: knapsack دقيق)؛ الدوا الخالص
//                 لانه حرج مابيصرفش من الميزانية.
//   staple      : E33-1: سلعة أساسية للبيت (zad_my_staples، «غلط» والباهتة مش فيها) معادها جه ومش في المخزن ولا على القايمة.
//                 واحدة بالكتير، وبتعدّي على نفس الميزانية ونفس زرار الإضافة اللي بيتراجع.
// قياس الدقة في docs/agent/E15_FORECAST_MEASUREMENT.md: دورة الشرا أدق من TSB للأكل والشرب، والجرعة أدق للدوا، وZAD_CALIBRATED_TSB مقفول.
// حساب بس: مفيش كتابة ولا فلوس بتتحرك. القاصر مالوش الشاشة دي.

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.6";
import type { SupabaseClient as SharedClient } from "jsr:@supabase/supabase-js@2";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { type Candidate, planMessages } from "../_shared/or/attentionBudget.ts";
import { medicineRunOut } from "../_shared/or/medicineRunOut.ts";
import { type Rpc, rankStoresForItem } from "../_shared/or/restockAvailabilityData.ts";
import { readTodaySurges } from "../_shared/or/trendSurgeRead.ts";
import { dueAfterDays, PURCHASE_SOURCES, purchaseDaysByItem, restockKey, restockVerdict } from "../_shared/restockCycle.ts";
import { type BillTxn, isSpend, monthIn, shiftMonth, utilityOf } from "../zad-brain/billAnomaly.ts";
import { localNowContext } from "../zad-brain/shared.ts";

type Row = Record<string, unknown>;
interface Out { status: number; body: Row }

const DAY = 86_400_000;
/** كام اقتراح بيتعرض في اليوم (وحدات انتباه؛ كل اقتراح بيكلف وحدة). */
export const SUGGESTION_BUDGET = 3;
export const PRICE_RISE_MIN = 0.1;
export const PRICE_MIN_OBS = 3;
export const PRICE_RECENT_DAYS = 14;
export const PRICE_BASE_DAYS = 60;
const SOON_MEDICINE_DAYS = 3;
const REORDER_MEDICINE_DAYS = 7;

const r1 = (n: number) => Math.round(n * 10) / 10;
const arDigits = (n: number) => String(n).replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);

export interface InventoryRow {
  id?: string;
  item_name: string | null;
  quantity: number | string | null;
  low_stock_threshold?: number | string | null;
  restock_mode?: string | null;
  category?: string | null;
}

export type StockStatus = "out" | "soon" | "ok";
export interface StockRow {
  name: string;
  status: StockStatus;
  necessity: "essential" | "regular";
  /** المصدر بالأرقام اللي اتحسب منها الحكم. */
  source: string;
}

/** حالة كل صنف من دورة الشرا. «ok» اللي مفيهوش حاجة تتعرض مابيرجعش (القايمة للي محتاج نظرة). */
export function stockRows(
  inventory: readonly InventoryRow[],
  purchaseObs: ReadonlyArray<{ item_name: string | null; observed_at: string | null }>,
  now: number,
): StockRow[] {
  const days = purchaseDaysByItem(purchaseObs);
  const out: StockRow[] = [];
  for (const it of inventory) {
    const name = String(it.item_name ?? "").trim();
    if (!name) continue;
    const purchaseDays = days.get(restockKey(name)) ?? [];
    const v = restockVerdict({
      name, category: it.category ?? null, quantity: it.quantity, threshold: it.low_stock_threshold,
      restockMode: it.restock_mode ?? null, purchaseDays,
    }, now);
    if (v.reason === "not_restocked" || v.reason === "occasional") continue;
    const status: StockStatus = v.reason === "empty" ? "out" : v.due ? "soon" : "ok";
    if (status === "ok") continue;
    const bought = new Set(purchaseDays.map((d) => d.slice(0, 10))).size;
    const basis = v.cycleDays === null ? "" : `دورة الشرا ${arDigits(v.cycleDays)} يوم${bought >= 2 ? ` (من ${arDigits(bought)} مرات شرا)` : " (تقدير من نوع الصنف)"}`;
    const since = v.daysSinceBought === null ? "" : `، وآخر شرا من ${arDigits(v.daysSinceBought)} يوم`;
    out.push({
      name, status, necessity: v.essential ? "essential" : "regular",
      source: status === "out" ? `الكمية صفر في المخزن` : `${basis}${since}`,
    });
  }
  const rank = (s: StockRow) => (s.status === "out" ? 0 : 1) * 10 + (s.necessity === "essential" ? 0 : 1);
  return out.sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name, "ar")).slice(0, 12);
}

export interface PharmacyRow {
  name: string | null;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose?: number | null;
  is_recurring?: boolean | null;
}

export type MedicineStatus = "out" | "soon" | "reorder" | "ok" | "as_needed";
export interface MedicineRow {
  name: string;
  status: MedicineStatus;
  days_left: number | null;
  source: string;
}

/** الدوا بالجرعة. من غير جدول جرعات = «عند الطلب» ومن غير توقع. */
export function medicineRows(items: readonly PharmacyRow[], today: string): MedicineRow[] {
  const out: MedicineRow[] = [];
  for (const m of items) {
    const name = String(m.name ?? "").trim();
    if (!name || m.remaining_quantity === null || m.remaining_quantity === undefined) continue;
    if (!(Number(m.daily_dose_count) > 0)) {
      if (Number(m.remaining_quantity) <= 0 && !m.is_recurring) continue;
      out.push({ name, status: "as_needed", days_left: null, source: "من غير جدول جرعات: مابنتوقعش بمعدل عام" });
      continue;
    }
    const r = medicineRunOut(m, today);
    if (!r) continue;
    const per = `${arDigits(r.remaining)} وحدة ÷ ${arDigits(r.dailyUnits)} في اليوم (جرعات اليوم × وحدات الجرعة)`;
    const status: MedicineStatus = r.remaining <= 0 ? "out" : r.daysLeft <= SOON_MEDICINE_DAYS ? "soon" : r.daysLeft <= REORDER_MEDICINE_DAYS ? "reorder" : "ok";
    if (status === "ok") continue;
    // ١.٤.٠ بيكتب عدد الأيام الناقص صفر، فالمش معروف بياخد الحالة اللي بيعرضها «من غير توقع».
    if (!r.daysKnown) {
      out.push({ name, status: "as_needed", days_left: null, source: "قرب يخلص، ومش معروف الجرعة كام وحدة" });
      continue;
    }
    out.push({ name, status, days_left: r.remaining <= 0 ? 0 : r.daysLeft, source: per });
  }
  const rank: Record<MedicineStatus, number> = { out: 0, soon: 1, reorder: 2, as_needed: 3, ok: 4 };
  return out.sort((a, b) => rank[a.status] - rank[b.status] || a.name.localeCompare(b.name, "ar")).slice(0, 10);
}

export interface PriceRow { item_name: string | null; price: number | null; timestamp: string | null }
export interface PriceRise { item: string; recent: number; before: number; pct: number; recent_n: number; before_n: number }

const median = (xs: number[]) => {
  const s = [...xs].sort((a, b) => a - b);
  const m = Math.floor(s.length / 2);
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
};

/** ارتفاع الوسيط في آخر ١٤ يوم عن وسيط ١٥–٦٠ يوم قبلها، لأصناف عندها ٣ ملاحظات على الأقل في كل جهة. */
export function priceRises(rows: readonly PriceRow[], now: number): PriceRise[] {
  const by = new Map<string, { name: string; recent: number[]; before: number[] }>();
  for (const r of rows) {
    const name = String(r.item_name ?? "").trim();
    const price = Number(r.price);
    const t = Date.parse(String(r.timestamp ?? ""));
    if (!name || !(price > 0) || !Number.isFinite(t) || t > now) continue;
    const age = (now - t) / DAY;
    if (age > PRICE_BASE_DAYS) continue;
    const g = by.get(restockKey(name)) ?? { name, recent: [], before: [] };
    (age <= PRICE_RECENT_DAYS ? g.recent : g.before).push(price);
    by.set(restockKey(name), g);
  }
  const out: PriceRise[] = [];
  for (const g of by.values()) {
    if (g.recent.length < PRICE_MIN_OBS || g.before.length < PRICE_MIN_OBS) continue;
    const recent = median(g.recent), before = median(g.before);
    const pct = recent / before - 1;
    if (pct < PRICE_RISE_MIN) continue;
    out.push({ item: g.name, recent: r1(recent), before: r1(before), pct: Math.round(pct * 100), recent_n: g.recent.length, before_n: g.before.length });
  }
  return out.sort((a, b) => b.pct - a.pct).slice(0, 5);
}

export interface BillRow { label: string; month: string; amount: number; last_year: number | null; pct_vs_last_year: number | null }

/** فاتورة كل مرفق في آخر شهر عنده (الشهر ده أو اللي فات) مقابل نفس الشهر السنة اللي فاتت. أرقام فعلية بس، من غير «متوقع». */
export function billComparison(txns: readonly BillTxn[], opts: { thisMonth: string; timeZone: string; currency: string | null }): BillRow[] {
  const by = new Map<string, { label: string; months: Map<string, number> }>();
  for (const t of txns) {
    if (!isSpend(t) || !(Number(t.amount) > 0)) continue;
    if (opts.currency && t.currency && t.currency.toUpperCase() !== opts.currency.toUpperCase()) continue;
    const u = utilityOf(t);
    if (!u) continue;
    const month = monthIn(t.created_at, opts.timeZone);
    if (!month) continue;
    const e = by.get(u.key) ?? { label: u.label, months: new Map<string, number>() };
    e.months.set(month, (e.months.get(month) ?? 0) + Math.abs(Number(t.amount)));
    by.set(u.key, e);
  }
  const fresh = new Set([opts.thisMonth, shiftMonth(opts.thisMonth, -1)]);
  const out: BillRow[] = [];
  for (const { label, months } of by.values()) {
    const latest = [...months.keys()].sort().at(-1);
    if (!latest || !fresh.has(latest)) continue;
    const amount = months.get(latest)!;
    const last = months.get(shiftMonth(latest, -12)) ?? null;
    out.push({ label, month: latest, amount: Math.round(amount), last_year: last === null ? null : Math.round(last), pct_vs_last_year: last && last > 0 ? Math.round((amount / last - 1) * 100) : null });
  }
  return out.sort((a, b) => a.label.localeCompare(b.label, "ar"));
}

export interface Suggestion {
  id: string;
  name: string;
  reason: "out" | "soon" | "medicine_out" | "medicine_soon";
  essential: boolean;
  /** E33-1: جاي من سمة «سلعة أساسية»، ومعاه السبب. reason بيفضل «soon» عشان النسخ الأقدم تعرضه صح. */
  staple?: boolean;
  source?: string;
}

export interface StapleRow { key: string; item: string; cycle_days: number; confidence_pct: number; last_bought: string }

/**
 * اقتراح واحد من السلع الأساسية: الأعلى ثقة وبعده الأكتر تأخير، بشرط معادها جه (dueAfterDays)، ومفيش منها في المخزن
 * (كمية صفر = مفيش)، ومش على القايمة المفتوحة، ومش معروضة أصلاً من دورة المخزن. شرا أحدث من حساب الليلة بيتحسب.
 */
export function stapleSuggestion(
  staples: readonly StapleRow[],
  inventory: readonly InventoryRow[],
  openList: ReadonlyArray<string | null>,
  stock: readonly StockRow[],
  purchaseObs: ReadonlyArray<{ item_name: string | null; observed_at: string | null }>,
  now: number,
): Suggestion | null {
  const taken = new Set([
    ...inventory.filter((i) => i.quantity === null || Number(i.quantity) > 0).map((i) => restockKey(String(i.item_name ?? ""))),
    ...openList.map((n) => restockKey(String(n ?? ""))),
    ...stock.map((s) => restockKey(s.name)),
  ]);
  const days = purchaseDaysByItem(purchaseObs);
  const due = staples.flatMap((s) => {
    const key = restockKey(s.item);
    if (taken.has(key)) return [];
    const last = [s.last_bought, ...(days.get(key) ?? [])].reduce((m, d) => Math.max(m, Date.parse(d) || 0), 0);
    const since = (now - last) / DAY;
    if (!last || since < dueAfterDays(s.cycle_days)) return [];
    return [{ ...s, since: Math.floor(since), over: since / s.cycle_days }];
  }).sort((a, b) => b.confidence_pct - a.confidence_pct || b.over - a.over)[0];
  if (!due) return null;
  return {
    id: `staple:${due.key}`, name: due.item, reason: "soon", essential: false, staple: true,
    source: `بتشتريه كل ${arDigits(due.cycle_days)} يوم تقريباً، وآخر مرة من ${arDigits(due.since)} يوم`,
  };
}

/**
 * اقتراحات «ضيفه للقايمة»: كل ناقص اقتراح. القيمة: خلص وضروري ٣، خلص أو قرب وضروري ٢، الباقي ١. الدوا الخالص (أو قرب خلاصه) حرج:
 * مابيصرفش من الميزانية. الباقي بيتختار بـplanMessages (knapsack دقيق) داخل [budget] وحدات.
 */
export function suggestionsFrom(
  stock: readonly StockRow[],
  medicine: readonly MedicineRow[],
  budget = SUGGESTION_BUDGET,
  staple: Suggestion | null = null,
): { shown: Suggestion[]; deferred: number } {
  const pool: Array<Suggestion & Candidate> = [];
  for (const m of medicine) {
    if (m.status === "out" || m.status === "soon") {
      pool.push({ id: `med:${m.name}`, name: m.name, reason: m.status === "out" ? "medicine_out" : "medicine_soon", essential: true, value: 5, cost: 1, critical: true });
    }
  }
  for (const s of stock) {
    const essential = s.necessity === "essential";
    pool.push({ id: `stock:${s.name}`, name: s.name, reason: s.status === "out" ? "out" : "soon", essential, value: s.status === "out" ? (essential ? 3 : 2) : essential ? 2 : 1, cost: 1, critical: false });
  }
  if (staple) pool.push({ ...staple, value: 2, cost: 1, critical: false });
  const plan = planMessages(pool, budget);
  const send = new Set(plan.send);
  return {
    shown: pool.filter((c) => send.has(c.id)).map(({ value: _v, cost: _c, critical: _x, ...suggestion }) => suggestion),
    deferred: pool.length - send.size,
  };
}

async function isMinor(sb: SupabaseClient, userId: string): Promise<boolean> {
  const { data, error } = await sb.rpc("zad_is_minor_user", { p_who: userId });
  return error ? true : data === true;
}

const settled = async <T>(p: PromiseLike<T>, fallback: T): Promise<{ value: T; failed: boolean }> => {
  try { return { value: await p, failed: false }; } catch { return { value: fallback, failed: true }; }
};

export async function stockSignals(sb: SupabaseClient, userId: string, now = new Date()): Promise<Out> {
  if (await isMinor(sb, userId)) return { status: 403, body: { ok: false, reason: "not_allowed" } };
  const familyId = await householdFamilyId(sb as unknown as SharedClient, userId);
  const { data: me } = await sb.from("zad_users").select("country,currency").eq("id", userId).maybeSingle();
  const user = (me ?? {}) as { country?: string | null; currency?: string | null };
  const { data: tz } = await sb.rpc("zad_market_timezone", { p_country: user.country ?? null });
  const timeZone = typeof tz === "string" && tz ? tz : "UTC";
  const ctx = localNowContext(timeZone, now);

  const [inv, obs, pharm, prices, txns] = await Promise.all([
    sb.from("zad_inventory").select("id,item_name,quantity,low_stock_threshold,restock_mode,category").or(householdFilter(userId, familyId)).limit(400),
    sb.from("zad_inventory_observations").select("item_name,observed_at").eq("user_id", userId).in("source", [...PURCHASE_SOURCES])
      .gte("observed_at", new Date(now.getTime() - 400 * DAY).toISOString()).limit(4000),
    sb.from("zad_pharmacy_items").select("name,remaining_quantity,daily_dose_count,units_per_dose,is_recurring").eq("user_id", userId).limit(200),
    user.currency
      ? sb.from("zad_crowd_price_index").select("item_name,price,timestamp").eq("currency", user.currency)
        .gte("timestamp", new Date(now.getTime() - PRICE_BASE_DAYS * DAY).toISOString()).limit(4000)
      : Promise.resolve({ data: [], error: null }),
    sb.from("zad_transactions").select("amount,is_expense,txn_kind,category,title,merchant_name,currency,created_at").eq("user_id", userId)
      .gte("created_at", new Date(now.getTime() - 400 * DAY).toISOString()).limit(5000),
  ]);
  if (inv.error || obs.error || pharm.error) return { status: 500, body: { ok: false, reason: "read_failed" } };

  const stock = stockRows((inv.data ?? []) as InventoryRow[], (obs.data ?? []) as Array<{ item_name: string | null; observed_at: string | null }>, now.getTime());
  const medicine = medicineRows((pharm.data ?? []) as PharmacyRow[], ctx.date);
  const rises = prices.error ? [] : priceRises((prices.data ?? []) as PriceRow[], now.getTime());
  const bills = txns.error ? [] : billComparison((txns.data ?? []) as BillTxn[], { thisMonth: ctx.date.slice(0, 7), timeZone, currency: user.currency ?? null });

  const rpc = sb as unknown as Rpc;
  const trends = await settled(readTodaySurges(rpc, { limit: 5 }), []);
  const country = String(user.country ?? "");
  const audience: Array<{ item: string; store: string; prob_pct: number; source: string }> = [];
  let audienceFailed = false;
  if (/^[A-Z]{2}$/.test(country)) {
    for (const s of stock.slice(0, 5)) {
      const ranked = await settled(rankStoresForItem(rpc, { country, item: s.name.toLowerCase().trim(), limit: 1 }), []);
      if (ranked.failed) { audienceFailed = true; continue; }
      const top = ranked.value[0];
      if (top) audience.push({ item: s.name, store: top.storeId, prob_pct: Math.round(top.prob * 100), source: "ملاحظات الجمهور آخر ٩٠ يوم (الأحدث وزنه أكبر)" });
    }
  }
  // القايمة أو السمات ماتقروش = مفيش اقتراح سلعة: مانعرفش إنها مش على القايمة.
  const [mine, list] = await Promise.all([
    sb.from("zad_my_staples").select("key,item,cycle_days,confidence_pct,last_bought").eq("user_id", userId).limit(40),
    sb.from("zad_shopping_list").select("item_name").or(householdFilter(userId, familyId)).eq("is_purchased", false).limit(500),
  ]);
  const staple = mine.error || list.error ? null : stapleSuggestion(
    (mine.data ?? []) as StapleRow[],
    (inv.data ?? []) as InventoryRow[],
    ((list.data ?? []) as Array<{ item_name: string | null }>).map((r) => r.item_name),
    stock,
    (obs.data ?? []) as Array<{ item_name: string | null; observed_at: string | null }>,
    now.getTime(),
  );
  const sug = suggestionsFrom(stock, medicine, SUGGESTION_BUDGET, staple);

  return {
    status: 200,
    body: {
      ok: true,
      currency: user.currency ?? "",
      stock, medicine,
      trends: trends.value.map((t) => ({
        item: t.item, count: t.count, baseline: r1(t.baseline), houses: t.houses,
        source: `${arDigits(t.houses)} بيوت، مقابل ~${arDigits(r1(t.baseline))} في العادة (أرقام مجمّعة، وصف مش نصيحة شرا)`,
      })),
      audience, price_rises: rises, bills,
      suggestions: sug.shown, suggestions_deferred: sug.deferred, suggestion_budget: SUGGESTION_BUDGET,
      // قنوات اتعذّرت (مش «مفيش»): الشاشة بتفرّق بين فاضي وعطلان.
      unavailable: [
        ...(trends.failed ? ["trends"] : []), ...(audienceFailed ? ["audience"] : []),
        ...(prices.error ? ["price_rises"] : []), ...(txns.error ? ["bills"] : []),
      ],
      // نموذج الفواتير الموسمي والمعايرة مقفولين: الشاشة بتقول إن «المتوقع» مش موجود بدل ما تخترعه.
      seasonal_bills_model: false,
    },
  };
}
