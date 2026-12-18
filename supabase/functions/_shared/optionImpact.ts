export type Option = { id: string; label: string; cost: number; minutesMoved: number; peopleAffected: number };
export type Rated = { id: string; label: string; line: string; best: boolean };

function nonNeg(n: number): number {
  return Number.isFinite(n) && n > 0 ? n : 0;
}

function toArabicIndic(n: number): string {
  const digits = "٠١٢٣٤٥٦٧٨٩";
  return String(Math.round(n))
    .split("")
    .map((c) => (c === "-" ? "−" : digits[Number(c)] ?? c))
    .join("");
}

function score(o: { cost: number; minutesMoved: number; peopleAffected: number }): number {
  return o.cost + o.minutesMoved * 0.5 + o.peopleAffected * 20;
}

function costPart(cost: number, budgetLeft: number): string {
  const over = Number.isNaN(budgetLeft) ? false : cost > budgetLeft;
  if (cost === 0) {
    let s = "بلا تكلفة";
    if (over) s += " (أكثر من المتبقي)";
    return s;
  }
  let s = `${toArabicIndic(cost)} من الميزانية`;
  if (over) s += " (أكثر من المتبقي)";
  return s;
}

function timePart(minutesMoved: number): string {
  if (minutesMoved === 0) return "الجدول كما هو";
  if (minutesMoved < 60) return `تأجيل ${toArabicIndic(minutesMoved)} دقيقة`;
  const h = Math.round(minutesMoved / 60);
  return `تأجيل ${toArabicIndic(h)} ساعة`;
}

/**
 * Rates options by cost, schedule delay, and affected people; marks at most one affordable option as `best`.
 * Accepts `Infinity` as `budgetLeft` when budget is unknown/unbounded.
 */
export function optionImpact(options: readonly Option[], budgetLeft: number): Rated[] {
  const normalized = options.map((o) => ({
    id: o.id,
    label: o.label,
    cost: nonNeg(o.cost),
    minutesMoved: nonNeg(o.minutesMoved),
    peopleAffected: nonNeg(o.peopleAffected),
  }));

  const budget = Number.isNaN(budgetLeft) ? -Infinity : budgetLeft;
  const affordable = normalized.filter((o) => o.cost <= budget);
  let bestId: string | null = null;
  if (affordable.length > 0) {
    const sorted = [...affordable].sort((a, b) => {
      const sa = score(a);
      const sb = score(b);
      if (sa !== sb) return sa - sb;
      if (a.cost !== b.cost) return a.cost - b.cost;
      return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
    });
    bestId = sorted[0].id;
  }

  return normalized.map((o) => {
    const line = `${costPart(o.cost, budgetLeft)}، ${timePart(o.minutesMoved)}`;
    return { id: o.id, label: o.label, line, best: o.id === bestId };
  });
}
