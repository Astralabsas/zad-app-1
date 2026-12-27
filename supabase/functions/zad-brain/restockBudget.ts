// م٥.٥ (ZAD_OR_PLAN): أولويات المخزن لما الفلوس قليلة. «معايا ٣٠٠ جنيه، أجيب إيه؟»
//
// المرشحين: أصناف المخزن اللي ميعادها جه (restockVerdict.due) وسطور القايمة اللي لسه ماتشترتش. الطبقة:
// ضروري = isEssential (restockCycle.ts)، مهم = صنف بيتعاد شراه بدورة، كمالي = الباقي. الضروري بيتأمن الأول
// والباقي knapsack بوزن الطبقة × الاستعجال (`_shared/or/pantryPriorities.ts`).
//
// **مفيش سعر مخترع.** السعر آخر سعر دفعه البيت (فواتيره وprice_index) بنفس العملة، وإلا سطر القايمة (estimated_price).
// الصنف اللي مالوش سعر معروف مابيدخلش الحساب، وبيطلع في «محتاج سعره» عشان العميل يقوله.

import { planRestock, type PurchaseRating, type RestockItem, type Tier } from "../_shared/or/pantryPriorities.ts";
import { healthFlag } from "./decideRestock.ts";
import type { PaidRow } from "./ownPurchasePrice.ts";
import { medicineRunOut, type RunOutRow } from "../_shared/or/medicineRunOut.ts";
import { priorCycleDays, restockKey, type RestockVerdict } from "../_shared/restockCycle.ts";

/** الفلوس بقرشين بالكتير. */
export const asMoney = (n: number) => Math.round(n * 100) / 100;

export type BudgetInventoryRow = { item_name: string | null; verdict: RestockVerdict };
export type BudgetListRow = { item_name: string | null; estimated_price: number | null };
export type PricePaid = { item_name: string | null; price: number | null; timestamp: string | null };

export type RatingRow = { item_name: string | null; rating: PurchaseRating; updated_at: string | null };

export type Candidate = {
  name: string;
  tier: Tier;
  daysLeft: number;
  price: number | null;
  priceSource: "list" | "paid" | null;
  rating?: PurchaseRating;
};

export type BudgetPlan = {
  budget: number;
  buy: Array<{ name: string; price: number; tier: Tier; source: "list" | "paid" }>;
  spent: number;
  left: number;
  essentialsShort: Array<{ name: string; price: number }>;
  skipped: Array<{ name: string; price: number; tier: Tier }>;
  needPrice: Array<{ name: string; tier: Tier }>;
  /** أدوية مستحقة، بالأيام الباقية. فاضي أو غايب = مفيش دوا في الخطة. */
  medicines?: DueMedicine[];
};

/** دوا فاضله كده أو أقل بيدخل أي خطة صرف قبل أي حاجة تانية. */
export const MEDICINE_DUE_DAYS = 7;

export type DueMedicine = { name: string; daysLeft: number; daysKnown?: boolean; price: number | null; priceSource: "list" | "paid" | null };

/** الأدوية المستحقة من الصيدلية، الأقرب للخلاص الأول. السعر من القايمة أو آخر دفع، من غير تخمين. */
export function medicinesDue(
  rows: ReadonlyArray<RunOutRow>,
  today: string,
  list: ReadonlyArray<BudgetListRow>,
  paid: ReadonlyMap<string, number>,
): DueMedicine[] {
  const listed = new Map<string, number>();
  for (const r of list) {
    const price = Number(r.estimated_price);
    if (Number.isFinite(price) && price > 0) listed.set(restockKey(String(r.item_name ?? "")), price);
  }
  const out = new Map<string, DueMedicine>();
  for (const row of rows) {
    const name = String(row.name ?? "").trim();
    const key = restockKey(name);
    const run = medicineRunOut(row, today);
    if (!key || out.has(key) || !run || run.daysLeft > MEDICINE_DUE_DAYS) continue;
    const price = paid.get(key) ?? listed.get(key) ?? null;
    out.set(key, { name, daysLeft: run.daysLeft, daysKnown: run.daysKnown, price, priceSource: paid.has(key) ? "paid" : price !== null ? "list" : null });
  }
  return [...out.values()].sort((a, b) => a.daysLeft - b.daysLeft);
}

/**
 * الدوا أولاً: فلوسه بتتحجز قبل أي حاجة، والباقي يتخطط له باللي فضل. لو دوا ماتغطاش (سعره مش معروف أو
 * الفلوس ماتكفيهوش) الباقي بيتقصر على الضروري، عشان كمالي مايتشريش على حساب الدوا.
 */
export async function planMedicineFirst(
  candidates: ReadonlyArray<Candidate>,
  budget: number,
  medicines: ReadonlyArray<DueMedicine>,
  solve: (candidates: ReadonlyArray<Candidate>, budget: number) => BudgetPlan | Promise<BudgetPlan>,
): Promise<BudgetPlan> {
  if (!medicines.length) return await solve(candidates, budget);
  const medKeys = new Set(medicines.map((m) => restockKey(m.name)));
  let left = budget;
  const buy: BudgetPlan["buy"] = [];
  const short: BudgetPlan["essentialsShort"] = [];
  const needPrice: BudgetPlan["needPrice"] = [];
  for (const m of medicines) {
    if (m.price === null) needPrice.push({ name: m.name, tier: "essential" });
    else if (m.price <= left) {
      buy.push({ name: m.name, price: m.price, tier: "essential", source: m.priceSource! });
      left = asMoney(left - m.price);
    } else short.push({ name: m.name, price: m.price });
  }
  const covered = !short.length && !needPrice.length;
  const rest = candidates.filter((c) => !medKeys.has(restockKey(c.name)));
  const plan = await solve(covered ? rest : rest.filter((c) => c.tier === "essential"), left);
  const waiting = covered ? [] : rest.filter((c) => c.tier !== "essential" && c.price !== null)
    .map((c) => ({ name: c.name, price: c.price!, tier: c.tier }));
  const spent = asMoney(budget - left + plan.spent);
  return {
    budget,
    buy: [...buy, ...plan.buy],
    spent,
    left: asMoney(budget - spent),
    essentialsShort: [...short, ...plan.essentialsShort],
    skipped: [...plan.skipped, ...waiting],
    needPrice: [...needPrice, ...plan.needPrice],
    medicines: [...medicines],
  };
}

export const TIER_ORDER: Record<Tier, number> = { essential: 0, important: 1, luxury: 2 };

function tierOf(v: RestockVerdict | null, name: string): Tier {
  if (v?.essential) return "essential";
  if (v && v.cycleDays !== null && v.reason !== "occasional" && v.reason !== "not_restocked") return "important";
  if (!v && priorCycleDays(name) !== null) return "important";
  return "luxury";
}

function daysLeftOf(v: RestockVerdict | null): number {
  if (!v) return 3;
  if (v.reason === "empty") return 0;
  if (v.cycleDays !== null && v.daysSinceBought !== null) return Math.max(0, v.cycleDays - v.daysSinceBought);
  return 3;
}

/** Receipt lines in [currency] as unit prices paid. */
export function purchasePrices(rows: readonly PaidRow[], currency: string): PricePaid[] {
  const cur = currency.trim().toUpperCase();
  return rows.filter((r) => cur && String(r.currency ?? "").trim().toUpperCase() === cur).flatMap((r) =>
    ((Array.isArray(r.lines) ? r.lines : []) as Array<Record<string, unknown> | null>).flatMap((line) => {
      const quantity = Number(line?.quantity) > 0 ? Number(line?.quantity) : 1;
      return [...new Set([line?.name, line?.product])].filter((n): n is string => typeof n === "string")
        .map((item_name) => ({ item_name, price: asMoney(Number(line?.price) / quantity), timestamp: r.created_at ?? null }));
    })
  );
}

/** آخر سعر دفعه البيت لكل صنف (بالمفتاح المطبّع). */
export function latestPaid(rows: ReadonlyArray<PricePaid>): Map<string, number> {
  const best = new Map<string, { price: number; at: number }>();
  for (const r of rows) {
    const key = restockKey(String(r.item_name ?? ""));
    const price = Number(r.price);
    if (!key || !Number.isFinite(price) || price <= 0) continue;
    const at = Date.parse(r.timestamp ?? "") || 0;
    const cur = best.get(key);
    if (!cur || at > cur.at) best.set(key, { price, at });
  }
  return new Map([...best].map(([k, v]) => [k, v.price]));
}

/** آخر تصنيف لكل صنف (بالمفتاح المطبّع). كذا فرد صنّفوا نفس الصنف: الأحدث بيكسب. */
export function latestRatings(rows: ReadonlyArray<RatingRow>): Map<string, PurchaseRating> {
  const best = new Map<string, { rating: PurchaseRating; at: number }>();
  for (const r of rows) {
    const key = restockKey(String(r.item_name ?? ""));
    if (!key) continue;
    const at = Date.parse(r.updated_at ?? "") || 0;
    const cur = best.get(key);
    if (!cur || at > cur.at) best.set(key, { rating: r.rating, at });
  }
  return new Map([...best].map(([k, v]) => [k, v.rating]));
}

/**
 * المرشحين: المستحق من المخزن + القايمة، من غير تكرار (القايمة بتكسب في السعر لو العميل كتبه).
 * «ما عجبنيش» مابيتقترحش من المخزن، بس لو العميل كتبه في القايمة بنفسه بيفضل من غير تصنيف.
 */
export function budgetCandidates(
  inventory: ReadonlyArray<BudgetInventoryRow>,
  list: ReadonlyArray<BudgetListRow>,
  paid: ReadonlyMap<string, number>,
  ratings: ReadonlyMap<string, PurchaseRating> = new Map(),
): Candidate[] {
  const verdicts = new Map<string, RestockVerdict>();
  for (const r of inventory) {
    const key = restockKey(String(r.item_name ?? ""));
    if (key) verdicts.set(key, r.verdict);
  }
  const out = new Map<string, Candidate>();
  for (const r of list) {
    const name = String(r.item_name ?? "").trim();
    const key = restockKey(name);
    if (!key || out.has(key)) continue;
    const v = verdicts.get(key) ?? null;
    const listPrice = Number(r.estimated_price);
    const price = paid.get(key) ?? (Number.isFinite(listPrice) && listPrice > 0 ? listPrice : null);
    const rating = ratings.get(key);
    out.set(key, {
      ...(rating && rating !== "disliked" ? { rating } : {}),
      name, tier: tierOf(v, name), daysLeft: daysLeftOf(v), price,
      priceSource: paid.has(key) ? "paid" : price !== null ? "list" : null,
    });
  }
  for (const r of inventory) {
    const name = String(r.item_name ?? "").trim();
    const key = restockKey(name);
    const rating = ratings.get(key);
    if (!key || out.has(key) || !r.verdict.due || rating === "disliked") continue;
    const price = paid.get(key) ?? null;
    out.set(key, {
      name, tier: tierOf(r.verdict, name), daysLeft: daysLeftOf(r.verdict), price, priceSource: price !== null ? "paid" : null,
      ...(rating ? { rating } : {}),
    });
  }
  return [...out.values()];
}

export function planOnBudget(candidates: ReadonlyArray<Candidate>, budget: number): BudgetPlan {
  const priced = candidates.filter((c) => c.price !== null);
  const items: RestockItem[] = priced.map((c, i) => ({ id: String(i), price: c.price!, tier: c.tier, daysLeft: c.daysLeft, rating: c.rating }));
  const plan = planRestock(items, budget);
  const byId = (id: string) => priced[Number(id)];
  const short = new Set(plan.essentialsShort);
  const sortTier = <T extends { tier: Tier }>(xs: T[]) => xs.sort((a, b) => TIER_ORDER[a.tier] - TIER_ORDER[b.tier]);
  return {
    budget,
    buy: sortTier(plan.buy.map((id) => {
      const c = byId(id);
      return { name: c.name, price: c.price!, tier: c.tier, source: c.priceSource! };
    })),
    spent: plan.spent,
    left: asMoney(budget - plan.spent),
    essentialsShort: plan.essentialsShort.map((id) => ({ name: byId(id).name, price: byId(id).price! })),
    skipped: sortTier(plan.skip.filter((id) => !short.has(id)).map((id) => ({ name: byId(id).name, price: byId(id).price!, tier: byId(id).tier }))),
    needPrice: sortTier(candidates.filter((c) => c.price === null).map((c) => ({ name: c.name, tier: c.tier }))),
  };
}

const TIER_LABEL: Record<Tier, string> = { essential: "ضروري", important: "مهم", luxury: "كمالي" };

/** نتيجة الأداة للموديل: كل رقم هنا من الحساب، والموديل بيحكيه بس. */
export function describeBudgetPlan(p: BudgetPlan, currency: string, avoid: readonly string[] = []): string {
  const m = (n: number) => `${asMoney(n)} ${currency}`.trim();
  if (!p.buy.length && !p.essentialsShort.length && !p.skipped.length && !p.needPrice.length) {
    return "مفيش حاجة مستحقة في المخزن ولا في القايمة دلوقتي — قول للعميل كده.";
  }
  const lines = [`الميزانية: ${m(p.budget)}.`];
  const meds = new Map((p.medicines ?? []).map((x) => [x.name, x]));
  if (meds.size) {
    lines.push(`الدوا الأول (ابدأ ردك بيه): ${[...meds].map(([n, d]) => d.daysKnown === false ? `${n} قرب يخلص ومش معروف بيكفي كام يوم` : d.daysLeft <= 0 ? `${n} مايكفيش النهارده` : `${n} فاضله ${d.daysLeft} يوم`).join("، ")}.`);
    const uncovered = [...p.essentialsShort, ...p.needPrice].filter((x) => meds.has(x.name)).map((x) => x.name);
    if (uncovered.length) lines.push(`${uncovered.join("، ")} لسه ماتغطاش في الفلوس دي، فالكمالي والمهم مستنيين لحد ما يتدبر.`);
  }
  if (p.buy.length) {
    lines.push(`اشتري (${m(p.spent)}، يفضل ${m(p.left)}):`);
    for (const b of p.buy) lines.push(`- ${b.name} — ${m(b.price)} (${meds.has(b.name) ? "دوا" : TIER_LABEL[b.tier]}${b.source === "paid" ? "، آخر سعر دفعتوه" : "، من القايمة"})`);
  } else {
    lines.push("مفيش صنف بسعر معروف يدخل في الميزانية دي.");
  }
  if (p.essentialsShort.length) {
    lines.push("ضروري مادخلش في الفلوس (قوله بوضوح):");
    for (const e of p.essentialsShort) lines.push(`- ${e.name} — ${m(e.price)}`);
  }
  if (p.skipped.length) lines.push(`يستنى: ${p.skipped.map((s) => `${s.name} (${m(s.price)})`).join("، ")}.`);
  if (p.needPrice.length) {
    lines.push(`محتاج سعره (مادخلش الحساب): ${p.needPrice.map((n) => `${n.name} (${TIER_LABEL[n.tier]})`).join("، ")}. ` +
      "اسأل العميل عن سعرهم لو عايز يدخلوا، ماتخمنش سعر.");
  }
  const flagged = [...new Set([...p.buy, ...p.essentialsShort, ...p.skipped, ...p.needPrice].map((x) => x.name))]
    .filter((n) => !meds.has(n))
    .flatMap((n) => {
      const flag = healthFlag(n, avoid);
      return flag ? [`${n} (فيه ${flag})`] : [];
    });
  if (flagged.length) {
    lines.push(`تنبيه حساسية (قوله قبل ما يشتري): ${flagged.join("، ")}. فيه ملاحظة حساسية متسجلة، فاسأله مين هياكله. ماتشيلوش من نفسك.`);
  }
  lines.push("الأرقام دي بس اللي تتقال. الأسعار آخر سعر معروف عند البيت، مش سعر المحل النهارده.");
  return lines.join("\n");
}
