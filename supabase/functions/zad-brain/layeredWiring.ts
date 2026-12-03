// توصيل planLayered (٣ طبقات) بأداة «أجيب إيه بالميزانية دي». مقفول افتراضياً (ZAD_LAYERED_SOLVE=1 يفتحه).
// نفس شكل BudgetPlan بالظبط، فـdescribeBudgetPlan مابيتغيرش. أي استثناء أو نتيجة مش مظبوطة = الخطة القديمة (planOnBudget).
// ملاحظة: layeredNumbers مالوش hook موجود في الأداة (الأرقام بترجع نص describeBudgetPlan)، فمش موصّل هنا.

import { type LayeredItem, type LayeredResult, planLayered, type SolveFn } from "../_shared/or/layeredSolve.ts";
import { urgency } from "../_shared/or/pantryPriorities.ts";
import { asMoney, type BudgetPlan, type Candidate, planOnBudget, TIER_ORDER } from "./restockBudget.ts";

export const LAYERED_SOLVE_FLAG = "ZAD_LAYERED_SOLVE";

export function layeredEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get(LAYERED_SOLVE_FLAG) ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

const LAYER_OF = { essential: "need", important: "goal", luxury: "luxury" } as const;

/** نفس planOnBudget بس بالحل ذي الطبقات. بيرمي لو النتيجة مش صالحة (المنادي بيرجع للقديم). */
export async function layeredPlan(candidates: ReadonlyArray<Candidate>, budget: number, solve?: SolveFn): Promise<BudgetPlan> {
  const priced = candidates.filter((c) => c.price !== null);
  const items: LayeredItem[] = priced.map((c, i) => ({
    id: String(i),
    amount: c.price!,
    high: c.price!,
    layer: LAYER_OF[c.tier],
    priority: urgency(c.daysLeft),
    // الصنف يا يتشترى كله يا مايتشتريش: تمويل جزئي بيتسحب ويرجع للباقي.
    ...(c.tier === "important" ? { min: c.price! } : {}),
  }));
  const res: LayeredResult = await planLayered({ available: budget, items }, solve);
  if (res.lines.length !== items.length) throw new Error("layered: lines mismatch");
  const byId = new Map(res.lines.map((l) => [l.id, l]));
  const buy: BudgetPlan["buy"] = [];
  const short: BudgetPlan["essentialsShort"] = [];
  const skipped: BudgetPlan["skipped"] = [];
  priced.forEach((c, i) => {
    const line = byId.get(String(i));
    if (!line) throw new Error("layered: missing line");
    if (line.funded) buy.push({ name: c.name, price: c.price!, tier: c.tier, source: c.priceSource! });
    else if (c.tier === "essential") short.push({ name: c.name, price: c.price! });
    else skipped.push({ name: c.name, price: c.price!, tier: c.tier });
  });
  const spent = asMoney(buy.reduce((s, b) => s + b.price, 0));
  if (spent > budget + 0.005) throw new Error("layered: over budget");
  const sortTier = <T extends { tier: Candidate["tier"] }>(xs: T[]) => xs.sort((a, b) => TIER_ORDER[a.tier] - TIER_ORDER[b.tier]);
  return {
    budget,
    buy: sortTier(buy),
    spent,
    left: asMoney(budget - spent),
    essentialsShort: short,
    skipped: sortTier(skipped),
    needPrice: sortTier(candidates.filter((c) => c.price === null).map((c) => ({ name: c.name, tier: c.tier }))),
  };
}

/** مابيرميش أبداً: أي فشل = planOnBudget القديمة. */
export async function planOnBudgetLayered(
  candidates: ReadonlyArray<Candidate>,
  budget: number,
  solve?: SolveFn,
): Promise<BudgetPlan> {
  try {
    return await layeredPlan(candidates, budget, solve);
  } catch {
    return planOnBudget(candidates, budget);
  }
}

/** نقطة الاختيار اللي الأداة بتناديها: الفلاج مقفول = القديمة بالظبط. */
export async function choosePlan(
  candidates: ReadonlyArray<Candidate>,
  budget: number,
  get: (k: string) => string | undefined,
  solve?: SolveFn,
): Promise<BudgetPlan> {
  return layeredEnabled(get) ? await planOnBudgetLayered(candidates, budget, solve) : planOnBudget(candidates, budget);
}
