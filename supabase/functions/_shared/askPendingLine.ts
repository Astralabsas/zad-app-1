export interface SentAsk {
  toAlias: string;
  question: string;
  created_at: string;
  status: string;
}

export function askPendingLines(
  asks: readonly SentAsk[],
  nowMs: number,
  max = 3,
): string[] {
  const valid = asks
    .filter((a) => a.status === "pending" || a.status === "delivered")
    .map((a) => {
      const t = Date.parse(a.created_at);
      return { a, t };
    })
    .filter((x) => !Number.isNaN(x.t))
    .sort((x, y) => x.t - y.t);

  const lines: string[] = [];
  for (const { a, t } of valid) {
    if (lines.length >= max) break;
    const h = Math.floor((nowMs - t) / 3_600_000);
    let age: string;
    if (h < 1) {
      age = "من شوية";
    } else if (h < 24) {
      age = `من ${h} ساعة`;
    } else {
      age = `من ${Math.floor(h / 24)} يوم`;
    }
    let q = a.question.trim();
    if (q.length > 40) {
      q = q.slice(0, 40) + "…";
    }
    lines.push(`سألت عقل ${a.toAlias} «${q}» ${age} ولسه مردش`);
  }
  return lines;
}
