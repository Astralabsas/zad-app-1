export type MonthEndInput = {
  balance: number; // money left now (major units, may be negative)
  daysToPayday: number; // whole days until next salary, >= 0
  dueBeforePayday: { label: string; amount: number }[]; // bills/installments not paid yet
  avgDailySpend: number; // recent average, >= 0
};

export type MonthEndPlan = {
  free: number; // balance - sum(dueBeforePayday), rounded to 2 decimals
  dailySafe: number; // free / max(daysToPayday,1), floored to 2 decimals, never below 0
  status: "ok" | "tight" | "short";
  shortBy: number; // > 0 only when status is "short": how much is missing, 2 decimals
  cutPerDay: number; // avgDailySpend - dailySafe when positive, else 0, 2 decimals
};

function round2(x: number): number {
  return Math.round(x * 100) / 100;
}
function floor2(x: number): number {
  return Math.floor(x * 100) / 100;
}
function safeNumber(n: unknown, fallback = 0): number {
  return typeof n === "number" && Number.isFinite(n) ? n : fallback;
}

export function monthEndPlan(i: MonthEndInput): MonthEndPlan {
  const balance = safeNumber(i.balance, 0);
  const avgDailySpend = safeNumber(i.avgDailySpend, 0);
  const days = Math.max(Math.floor(i.daysToPayday ?? 0), 0);
  const daysDivisor = days === 0 ? 1 : days;

  const dueSum = i.dueBeforePayday?.reduce((sum, d) => {
    const amt = safeNumber(d.amount, 0);
    return amt > 0 ? sum + amt : sum;
  }, 0) ?? 0;

  const freeRaw = balance - dueSum;
  const free = round2(freeRaw);

  const dailySafeRaw = freeRaw / daysDivisor;
  const dailySafe = Math.max(0, floor2(dailySafeRaw));

  let status: "ok" | "tight" | "short";
  let shortBy = 0;
  if (free < 0) {
    status = "short";
    shortBy = round2(-free);
  } else if (dailySafe < avgDailySpend) {
    status = "tight";
  } else {
    status = "ok";
  }

  const cutPerDayRaw = avgDailySpend - dailySafe;
  const cutPerDay = cutPerDayRaw > 0 ? round2(cutPerDayRaw) : 0;

  return {
    free,
    dailySafe,
    status,
    shortBy,
    cutPerDay,
  };
}
