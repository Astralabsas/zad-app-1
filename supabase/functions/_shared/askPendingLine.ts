export interface SentAsk {
  toAlias: string;
  question: string;
  created_at: string;
  status: string;
  /** A question that went to the person, not to their Zad: open for two days, and answered in their own words. */
  free?: boolean;
}

const HOUR = 3_600_000;
const asked = (a: SentAsk) => `سألت ${a.free ? "" : "عقل "}${a.toAlias} «${cut(a.question)}»`;
const cut = (question: string) => {
  const q = question.trim();
  return q.length > 40 ? q.slice(0, 40) + "…" : q;
};

/** Asks the user sent that came back in the last 24 h (a free question: 48 h), newest first. A decline carries no reason. */
export function askAnsweredLines(
  asks: readonly (SentAsk & { done_at?: string | null; answer?: string })[],
  nowMs: number,
  max = 3,
): string[] {
  return asks
    .filter((a) => a.status === "declined" || (a.status === "done" && !!a.answer))
    .map((a) => ({ a, t: Date.parse(a.done_at ?? a.created_at) }))
    .filter((x) => nowMs - x.t <= (x.a.free ? 48 : 24) * HOUR) // NaN fails the comparison
    .sort((x, y) => y.t - x.t)
    .slice(0, max)
    .map(({ a }) =>
      `${asked(a)} ` + (a.status === "done" ? `ورد: ${a.answer}` : "واختار مايردش")
    );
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
    .filter((x) => !Number.isNaN(x.t) && !(x.a.free && nowMs - x.t > 48 * HOUR))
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
    lines.push(`${asked(a)} ${age} ولسه مردش`);
  }
  return lines;
}
