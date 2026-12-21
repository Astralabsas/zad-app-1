export type Outcome = "good" | "bad" | "neutral";

export interface Done {
  domain: string;
  outcome: Outcome;
  at: string; // ISO
}

export interface Tally {
  domain: string;
  tries: number;
  good: number;
  bad: number;
  rate: number;
}

export function tally(rows: Done[], nowMs: number, windowDays = 365): Tally[] {
  const windowMs = windowDays * 24 * 60 * 60 * 1000;
  const cutoffMs = nowMs - windowMs;

  const map = new Map<string, { tries: number; good: number; bad: number }>();

  for (const row of rows) {
    const t = Date.parse(row.at);
    if (Number.isNaN(t)) continue;
    if (t < cutoffMs) continue;
    if (t > nowMs) continue;

    let entry = map.get(row.domain);
    if (!entry) {
      entry = { tries: 0, good: 0, bad: 0 };
      map.set(row.domain, entry);
    }

    entry.tries++;
    if (row.outcome === "good") entry.good++;
    else if (row.outcome === "bad") entry.bad++;
  }

  const result: Tally[] = [];
  for (const [domain, entry] of map) {
    const denom = entry.good + entry.bad;
    const rate = denom === 0 ? 0 : entry.good / denom;
    result.push({
      domain,
      tries: entry.tries,
      good: entry.good,
      bad: entry.bad,
      rate,
    });
  }

  result.sort((a, b) => {
    if (b.tries !== a.tries) return b.tries - a.tries;
    return a.domain.localeCompare(b.domain);
  });

  return result;
}

export function lessonLine(t: Tally): string | null {
  if (t.tries < 3) return null;
  const denom = t.good + t.bad;
  if (denom < 3) return null;

  if (t.rate >= 0.67) {
    return `اللي بتعمله في ${t.domain} بينفع غالباً (${t.good} من ${denom})`;
  }
  if (t.rate <= 0.33) {
    return `${t.domain}: آخر مرات ماجابتش نتيجة (${t.bad} من ${denom})، نجرب طريقة تانية؟`;
  }
  return null;
}
