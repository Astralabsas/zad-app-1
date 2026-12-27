export type Income = { amount: number; created_at: string }; // ISO
export type PaydayHint = {
  amount: number;
  at: string;
  reason: "near_day" | "big_income";
} | null;

/**
 * Detect payday hint.
 */
export function paydayHint(
  incomes: Income[],
  cycleStartDay: number | null,
  lastAnchorAt: string | null,
  now: Date,
): PaydayHint {
  const nowMs = now.getTime();

  // Helper to parse date strings as UTC ms
  const toMs = (s: string) => Date.parse(s);

  // Filter valid incomes (finite, >0)
  const valid = incomes.filter((i) =>
    Number.isFinite(i.amount) && i.amount > 0
  );

  // Compute typical median from incomes older than 20 days
  const olderThan20 = valid.filter((i) => toMs(i.created_at) <= nowMs - 20 * 24 * 60 * 60 * 1000);
  let typical: number | null = null;
  if (olderThan20.length >= 2) {
    const amounts = olderThan20.map((i) => i.amount).sort((a, b) => a - b);
    const mid = Math.floor(amounts.length / 2);
    typical = amounts.length % 2 === 1 ? amounts[mid] : (amounts[mid - 1] + amounts[mid]) / 2;
  }

  // Determine max amount in last 35 days (for fallback)
  const max35 = (() => {
    const limit = nowMs - 35 * 24 * 60 * 60 * 1000;
    const recent = valid.filter((i) => {
      const t = toMs(i.created_at);
      return t >= limit && t <= nowMs;
    });
    if (recent.length === 0) return null;
    return Math.max(...recent.map((i) => i.amount));
  })();

  // Candidates: incomes within last 3 days and after anchor if set
  const threeDaysAgo = nowMs - 3 * 24 * 60 * 60 * 1000;
  const candidates = valid.filter((i) => {
    const t = toMs(i.created_at);
    if (t < threeDaysAgo || t > nowMs) return false;
    if (lastAnchorAt !== null && t <= toMs(lastAnchorAt)) return false;
    if (typical !== null) return i.amount >= 0.6 * typical;
    return max35 !== null && i.amount === max35;
  });

  if (candidates.length === 0) return null;

  // Choose latest candidate
  const latest = candidates.reduce((a, b) =>
    toMs(a.created_at) >= toMs(b.created_at) ? a : b
  );

  // Determine reason
  let reason: "near_day" | "big_income" = "big_income";
  if (cycleStartDay !== null) {
    const day = new Date(latest.created_at).getUTCDate(); // 1..31
    const diff = Math.abs(day - cycleStartDay);
    const distance = Math.min(diff, 31 - diff);
    if (distance <= 3) {
      reason = "near_day";
    } else if (typical !== null) {
      if (latest.amount < typical) return null; // far from cycle day needs full typical
      reason = "big_income";
    } else {
      reason = "big_income";
    }
  }

  return { amount: latest.amount, at: latest.created_at, reason };
}
