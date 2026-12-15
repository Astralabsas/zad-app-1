export type Income = { amount: number; created_at: string }; // ISO

export type PaydayHint = {
  amount: number;
  at: string;
  reason: "near_day" | "big_income";
} | null;

export function paydayHint(
  incomes: Income[],
  cycleStartDay: number | null,
  lastAnchorAt: string | null,
  now: Date,
): PaydayHint {
  const nowMs = now.getTime();
  const threeDaysMs = 3 * 24 * 60 * 60 * 1000;
  const twentyDaysMs = 20 * 24 * 60 * 60 * 1000;
  const thirtyFiveDaysMs = 35 * 24 * 60 * 60 * 1000;

  const anchorMs = lastAnchorAt !== null ? new Date(lastAnchorAt).getTime() : null;

  // 1. Calculate typical: median of amounts of ALL given incomes older than 20 days (finite, > 0)
  const olderIncomes = incomes.filter((inc) => {
    if (typeof inc.amount !== "number" || !Number.isFinite(inc.amount) || inc.amount <= 0) {
      return false;
    }
    const t = new Date(inc.created_at).getTime();
    if (Number.isNaN(t)) return false;
    return t < nowMs - twentyDaysMs;
  });

  let typical: number | null = null;
  if (olderIncomes.length >= 2) {
    const sorted = olderIncomes.map((inc) => inc.amount).sort((a, b) => a - b);
    const mid = Math.floor(sorted.length / 2);
    if (sorted.length % 2 === 1) {
      typical = sorted[mid];
    } else {
      typical = (sorted[mid - 1] + sorted[mid]) / 2;
    }
  }

  // 2. Find max income of the last 35 days (used if typical is null)
  let maxLast35 = -Infinity;
  if (typical === null) {
    for (const inc of incomes) {
      if (typeof inc.amount !== "number" || !Number.isFinite(inc.amount) || inc.amount <= 0) {
        continue;
      }
      const t = new Date(inc.created_at).getTime();
      if (Number.isNaN(t)) continue;
      if (t >= nowMs - thirtyFiveDaysMs && t <= nowMs) {
        if (inc.amount > maxLast35) {
          maxLast35 = inc.amount;
        }
      }
    }
  }

  // 3. Filter candidate incomes created within the last 3 days before now (inclusive),
  // strictly after lastAnchorAt when set.
  const candidates = incomes.filter((inc) => {
    if (typeof inc.amount !== "number" || !Number.isFinite(inc.amount) || inc.amount <= 0) {
      return false;
    }
    const t = new Date(inc.created_at).getTime();
    if (Number.isNaN(t)) return false;
    if (t < nowMs - threeDaysMs || t > nowMs) return false;
    if (anchorMs !== null && !Number.isNaN(anchorMs) && t <= anchorMs) return false;
    return true;
  });

  // Sort latest first so we find the latest qualifying candidate
  candidates.sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime());

  const hasCycleStartDay = cycleStartDay !== null &&
    Number.isInteger(cycleStartDay) &&
    cycleStartDay >= 1 &&
    cycleStartDay <= 31;

  for (const candidate of candidates) {
    const candDate = new Date(candidate.created_at);
    const d = candDate.getUTCDate();

    let isNearDay = false;
    let distance = Infinity;
    if (hasCycleStartDay) {
      const diff = Math.abs(d - cycleStartDay!);
      distance = Math.min(diff, 31 - diff);
      isNearDay = distance <= 3;
    }

    let qualifies = false;
    if (typical !== null) {
      if (hasCycleStartDay && distance > 3) {
        qualifies = candidate.amount >= 1.0 * typical;
      } else {
        qualifies = candidate.amount >= 0.6 * typical;
      }
    } else {
      qualifies = maxLast35 > -Infinity && candidate.amount >= maxLast35;
    }

    if (qualifies) {
      const reason: "near_day" | "big_income" = isNearDay ? "near_day" : "big_income";
      return {
        amount: candidate.amount,
        at: candidate.created_at,
        reason,
      };
    }
  }

  return null;
}
