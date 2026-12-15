export type Option = { id: string; label: string; cost: number; minutesMoved: number; peopleAffected: number };
export type Rated = { id: string; label: string; line: string; best: boolean };

function toArabicIndic(n: number): string {
  const digits = "٠١٢٣٤٥٦٧٨٩";
  return String(Math.round(n))
    .split("")
    .map((c) => (c === "-" ? "−" : digits[Number(c)] ?? c))
    .join("");
}

function score(o: Option): number {
  return o.cost + o.minutesMoved * 0.5 + o.peopleAffected * 20;
}

function costPart(cost: number, budgetLeft: number): string {
  if (cost === 0) {
    let s = "من غير تكلفة";
    if (cost > budgetLeft) s += " (أكتر من المتبقي)";
    return s;
  }
  let s = `${toArabicIndic(cost)} من الميزانية`;
  if (cost > budgetLeft) s += " (أكتر من المتبقي)";
  return s;
}

function timePart(minutesMoved: number): string {
  if (minutesMoved === 0) return "الجدول زي ما هو";
  if (minutesMoved < 60) return `تأجيل ${toArabicIndic(minutesMoved)} دقيقة`;
  const h = Math.round(minutesMoved / 60);
  return `تأجيل ${toArabicIndic(h)} ساعة`;
}

export function optionImpact(options: Option[], budgetLeft: number): Rated[] {
  const affordable = options.filter((o) => o.cost <= budgetLeft);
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

  return options.map((o) => {
    const line = `${costPart(o.cost, budgetLeft)}، ${timePart(o.minutesMoved)}`;
    return { id: o.id, label: o.label, line, best: o.id === bestId };
  });
}
