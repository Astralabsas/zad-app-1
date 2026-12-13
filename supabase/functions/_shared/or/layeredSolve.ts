// P4.2 + P4.6: حل بـ٣ طبقات بالترتيب (ضروري صلب ← أهداف ← رفاهية). نقي: من غير DB ولا شبكة. مش موصّل لسه.
// الضروري بيتحجز على الطرف العالي من النطاق (high)، والأهداف والرفاهية على المتوسط (amount).
// كل طبقة: HiGHS عبر lp.ts، ولو فشل (استثناء أو مش optimal) رجوع لحل جشع بنسبة الأولوية/المبلغ.
import { roundMoney } from "../money.ts";
import { type LpModel, type LpResult, solveLp } from "./lp.ts";

export type Layer = "need" | "goal" | "luxury";
export type LayerPath = "lp" | "greedy" | "none";
export type SolveFn = (m: LpModel) => Promise<LpResult>;

export interface LayeredItem {
  id: string;
  /** المتوسط. */
  amount: number;
  /** الطرف العالي من نطاق التوقع. الافتراضي = amount. */
  high?: number;
  layer: Layer;
  /** الأعلى أولاً. الافتراضي 0. */
  priority?: number;
  /** للأهداف: أقل تمويل مقبول. تمويل جزئي أقل منه بيتسحب ويرجع للباقي. */
  min?: number;
}

export interface LayeredInput {
  available: number;
  items: LayeredItem[];
}

export interface LayeredLine {
  id: string;
  layer: Layer;
  funded: boolean;
  fundedAmount: number;
}

export interface LayeredResult {
  lines: LayeredLine[];
  leftover: number;
  /** مجموع high الضروري مطروح منه المتاح، لو الضروري أكبر من المتاح. */
  needsShortfall: number;
  needsFeasible: boolean;
  /** الضروري من غير solver: none لو اتغطى كله، greedy لو العجز اتوزع بالأولوية. */
  paths: Record<Layer, LayerPath>;
  fallbackReason?: "solver_infeasible" | "solver_unavailable";
}

const r2 = (n: number) => roundMoney(n);
const floor2 = (n: number) => Math.floor(n * 100 + 1e-6) / 100;
const EPS = 1e-6;
// فرق صغير بيكسر التعادل بترتيب الـid بشكل ثابت داخل الـsolver.
const TIE = 1e-4;

function nonNeg(v: unknown, what: string): number {
  if (typeof v !== "number" || !Number.isFinite(v) || v < 0) {
    throw new RangeError(`${what} must be a finite number >= 0`);
  }
  return v;
}

function validate(input: LayeredInput): void {
  nonNeg(input.available, "available");
  const seen = new Set<string>();
  for (const it of input.items) {
    if (seen.has(it.id)) throw new RangeError(`duplicate item id ${it.id}`);
    seen.add(it.id);
    const a = nonNeg(it.amount, `amount of ${it.id}`);
    if (it.high !== undefined && nonNeg(it.high, `high of ${it.id}`) < a) {
      throw new RangeError(`high of ${it.id} is below amount`);
    }
    if (it.min !== undefined) nonNeg(it.min, `min of ${it.id}`);
    if (it.priority !== undefined && !Number.isFinite(it.priority)) {
      throw new RangeError(`priority of ${it.id} must be finite`);
    }
  }
}

const prio = (it: LayeredItem) => it.priority ?? 0;
const required = (it: LayeredItem) => it.high ?? it.amount;

/** الأولوية الأعلى، ثم الـid. */
function byPriority(a: LayeredItem, b: LayeredItem): number {
  return prio(b) - prio(a) || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
}

/** نسبة الأولوية/المبلغ، ثم الأولوية، ثم الـid. */
function byRatio(a: LayeredItem, b: LayeredItem): number {
  const ra = a.amount > 0 ? prio(a) / a.amount : Infinity;
  const rb = b.amount > 0 ? prio(b) / b.amount : Infinity;
  if (ra !== rb) return rb > ra ? 1 : -1;
  return byPriority(a, b);
}

/** مبلغ التمويل لكل صنف (id -> فلوس). */
type Funding = Map<string, number>;
type LayerSolver = (items: LayeredItem[], remaining: number, solve: SolveFn) => Promise<Funding | "infeasible">;

function greedyGoals(items: LayeredItem[], remaining: number): Funding {
  const out: Funding = new Map();
  let left = remaining;
  for (const it of [...items].sort(byRatio)) {
    const give = Math.min(it.amount, floor2(left));
    out.set(it.id, give);
    left -= give;
  }
  return out;
}

function greedyLuxury(items: LayeredItem[], remaining: number): Funding {
  const out: Funding = new Map();
  let left = remaining;
  for (const it of [...items].sort(byRatio)) {
    if (it.amount <= left + EPS) {
      out.set(it.id, it.amount);
      left -= it.amount;
    } else out.set(it.id, 0);
  }
  return out;
}

async function lpLayer(
  items: LayeredItem[],
  remaining: number,
  solve: SolveFn,
  whole: boolean,
): Promise<Funding | "infeasible"> {
  const sorted = [...items].sort(byPriority);
  const vars: LpModel["vars"] = [];
  const objective: Record<string, number> = {};
  const terms: Record<string, number> = {};
  sorted.forEach((it, i) => {
    const n = `v${i}`;
    vars.push({ name: n, lb: 0, ub: 1, ...(whole ? { integer: true } : {}) });
    objective[n] = prio(it) + TIE * (sorted.length - i);
    terms[n] = it.amount;
  });
  const res = await solve({
    sense: "max",
    objective,
    vars,
    constraints: [{ name: "cap", terms, op: "<=", rhs: remaining }],
  });
  if (res.status !== "optimal") return "infeasible";
  const out: Funding = new Map();
  let total = 0;
  sorted.forEach((it, i) => {
    const x = Math.min(1, Math.max(0, res.values[`v${i}`] ?? 0));
    const give = whole ? (x > 0.5 ? it.amount : 0) : Math.min(it.amount, floor2(x * it.amount));
    out.set(it.id, give);
    total += give;
  });
  return total <= remaining + EPS ? out : "infeasible";
}

const lpGoals: LayerSolver = (i, r, s) => lpLayer(i, r, s, false);
const lpLuxury: LayerSolver = (i, r, s) => lpLayer(i, r, s, true);

/** تخصيص المتاح على ٣ طبقات بالترتيب. بيرمي RangeError على مدخلات غلط. مابيسقطش ضروري بصمت. */
export async function planLayered(input: LayeredInput, solve: SolveFn = solveLp): Promise<LayeredResult> {
  validate(input);
  const needs = input.items.filter((i) => i.layer === "need").sort(byPriority);
  const goals = input.items.filter((i) => i.layer === "goal").sort(byPriority);
  const luxuries = input.items.filter((i) => i.layer === "luxury").sort(byPriority);
  const paths: Record<Layer, LayerPath> = { need: "none", goal: "none", luxury: "none" };
  let fallbackReason: LayeredResult["fallbackReason"];
  const funding: Funding = new Map();

  // الطبقة ١: الضروري صلب على high.
  const needTotal = needs.reduce((s, n) => s + required(n), 0);
  const needsShortfall = needTotal > input.available + EPS ? r2(needTotal - input.available) : 0;
  const needsFeasible = needsShortfall === 0;
  let remaining = input.available;
  if (needsFeasible) {
    for (const n of needs) funding.set(n.id, required(n));
    remaining -= needTotal;
  } else {
    // مش كفاية: الأولوية الأعلى الأول، والكل يفضل ظاهر في النتيجة.
    paths.need = "greedy";
    for (const n of needs) {
      const give = Math.min(required(n), floor2(remaining));
      funding.set(n.id, give);
      remaining -= give;
    }
  }
  remaining = Math.max(0, r2(remaining));

  const runLayer = async (
    layer: "goal" | "luxury",
    items: LayeredItem[],
    lp: LayerSolver,
    greedyFn: (items: LayeredItem[], remaining: number) => Funding,
  ) => {
    if (items.length === 0 || remaining <= EPS) {
      for (const it of items) funding.set(it.id, 0);
      return;
    }
    let f: Funding | "infeasible";
    try {
      f = await lp(items, remaining, solve);
      if (f === "infeasible") fallbackReason ??= "solver_infeasible";
    } catch {
      f = "infeasible";
      fallbackReason ??= "solver_unavailable";
    }
    if (f === "infeasible") {
      paths[layer] = "greedy";
      f = greedyFn(items, remaining);
    } else paths[layer] = "lp";
    if (layer === "goal") {
      // تمويل جزئي تحت الحد الأدنى بيتسحب ويرجع للباقي.
      for (const it of items) {
        const g = f.get(it.id) ?? 0;
        if (g > 0 && g < it.amount && it.min !== undefined && g < it.min) f.set(it.id, 0);
      }
    }
    for (const [id, v] of f) {
      funding.set(id, v);
      remaining -= v;
    }
    remaining = Math.max(0, r2(remaining));
  };

  await runLayer("goal", goals, lpGoals, greedyGoals);
  await runLayer("luxury", luxuries, lpLuxury, greedyLuxury);

  const lines: LayeredLine[] = [];
  const groups: [Layer, LayeredItem[]][] = [["need", needs], ["goal", goals], ["luxury", luxuries]];
  for (const [layer, items] of groups) {
    for (const it of items) {
      const fundedAmount = r2(funding.get(it.id) ?? 0);
      const target = layer === "need" ? required(it) : it.amount;
      lines.push({ id: it.id, layer, funded: fundedAmount >= target - 0.005, fundedAmount });
    }
  }
  const total = lines.reduce((s, l) => s + l.fundedAmount, 0);
  return {
    lines,
    leftover: Math.max(0, r2(input.available - total)),
    needsShortfall,
    needsFeasible,
    paths,
    ...(fallbackReason ? { fallbackReason } : {}),
  };
}

/** كل رقم الرد ممكن يقتبسه، للتمرير لـcheckNumbers (numberGuard.ts). */
export function layeredNumbers(input: LayeredInput, result: LayeredResult): number[] {
  const out = new Set<number>([input.available, result.leftover, result.needsShortfall]);
  const byLayer: Record<Layer, number> = { need: 0, goal: 0, luxury: 0 };
  for (const l of result.lines) {
    out.add(l.fundedAmount);
    byLayer[l.layer] += l.fundedAmount;
  }
  for (const k of Object.keys(byLayer) as Layer[]) out.add(r2(byLayer[k]));
  out.add(r2(byLayer.need + byLayer.goal + byLayer.luxury));
  for (const it of input.items) {
    out.add(it.amount);
    out.add(required(it));
    if (it.min !== undefined) out.add(it.min);
  }
  return [...out];
}
