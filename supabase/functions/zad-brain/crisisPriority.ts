// E28-3: تداخل القرارات وقت الأزمة. لما الفلوس لحد القبض مش كفاية، الترتيب ثابت:
// ضروريات وأقساط ودوا أولاً ← تأجيل الرفاهيات ← خطة إنقاذ بضغطة (اقتراح بس، العميل هو اللي يأكّد: مفيش تنفيذ صامت على فلوس).
// دالة صرفة على أرقام البيت، من غير موديل. `ZAD_LAYERED_SOLVE` مقفول لحد القياس، فده الترتيب البسيط الثابت.

export type OutflowTier = "must" | "luxury";
export type OutflowKind = "medicine" | "installment" | "bill" | "grocery" | "rent" | "school" | "transport" | "other";

export interface Outflow {
  name: string;
  amount: number;
  kind: OutflowKind;
  /** تاريخ الاستحقاق ISO؛ الأقرب أول جوه نفس الدرجة. */
  due?: string | null;
}

const MUST: ReadonlySet<OutflowKind> = new Set(["medicine", "installment", "bill", "grocery", "rent", "school", "transport"]);
// جوه الضروريات: الدوا الأول ثم الإيجار والأقساط والفواتير ثم الأكل والمدرسة والمواصلات.
const RANK: Record<OutflowKind, number> = {
  medicine: 0, rent: 1, installment: 2, bill: 3, grocery: 4, school: 5, transport: 6, other: 9,
};

export const tierOf = (k: OutflowKind): OutflowTier => (MUST.has(k) ? "must" : "luxury");

export interface RescuePlan {
  /** في أزمة؟ يعني الضروريات لوحدها مش مغطّاها الرصيد. */
  crisis: boolean;
  payNow: Outflow[];
  /** رفاهيات اتأجلت (اقتراح، العميل يأكّد). */
  defer: Outflow[];
  /** ضروريات ما اتغطتش: لازم قرار من العميل (أقساط تتأجل بالتفاوض أو دخل إضافي). */
  uncovered: Outflow[];
  shortfall: number;
  /** الرفاهيات اللي لسه ينفع تتدفع بعد الضروريات. */
  luxuryAffordable: Outflow[];
}

export function rescuePlan(available: number, outflows: readonly Outflow[]): RescuePlan {
  const cash = Number.isFinite(available) ? available : 0;
  const clean = outflows.filter((o) => Number.isFinite(o.amount) && o.amount > 0);
  const byDue = (a: Outflow, b: Outflow) => (a.due ?? "9999").localeCompare(b.due ?? "9999") || a.amount - b.amount;
  const musts = clean.filter((o) => tierOf(o.kind) === "must").sort((a, b) => RANK[a.kind] - RANK[b.kind] || byDue(a, b));
  const lux = clean.filter((o) => tierOf(o.kind) === "luxury").sort(byDue);

  let left = cash;
  const payNow: Outflow[] = [];
  const uncovered: Outflow[] = [];
  for (const o of musts) {
    if (o.amount <= left) { payNow.push(o); left -= o.amount; } else uncovered.push(o);
  }
  const crisis = uncovered.length > 0;
  const luxuryAffordable: Outflow[] = [];
  const defer: Outflow[] = [];
  for (const o of lux) {
    if (!crisis && o.amount <= left) { luxuryAffordable.push(o); left -= o.amount; } else defer.push(o);
  }
  const shortfall = Math.round(uncovered.reduce((s, o) => s + o.amount, 0) * 100) / 100;
  return { crisis, payNow, defer, uncovered, shortfall, luxuryAffordable };
}
