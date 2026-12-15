export type MonthEndInput = {
  balance: number;
  daysToPayday: number;
  dueBeforePayday: { label: string; amount: number }[];
  avgDailySpend: number;
};

export type MonthEndPlan = {
  free: number;
  dailySafe: number;
  status: "ok" | "tight" | "short";
  shortBy: number;
  cutPerDay: number;
};

export function monthEndPlan(i: MonthEndInput): MonthEndPlan {
  const balance = Number.isFinite(i.balance) ? i.balance : 0;
  const avgDailySpend = Number.isFinite(i.avgDailySpend) ? i.avgDailySpend : 0;
  const days = Number.isFinite(i.daysToPayday) ? i.daysToPayday : 0;
  const effectiveDays = Math.max(days, 1);

  const validDues = i.dueBeforePayday.filter(
    (d) => Number.isFinite(d.amount) && d.amount > 0,
  );
  const totalDues = validDues.reduce((sum, d) => sum + d.amount, 0);

  const rawFree = balance - totalDues;
  const free = Math.round(rawFree * 100) / 100;

  let dailySafe: number;
  let status: "ok" | "tight" | "short";
  let shortBy: number;
  let cutPerDay: number;

  if (free < 0) {
    status = "short";
    shortBy = Math.round(-free * 100) / 100;
    dailySafe = 0;
    cutPerDay = Math.round((avgDailySpend - 0) * 100) / 100;
    if (cutPerDay < 0) cutPerDay = 0;
  } else {
    shortBy = 0;
    const rawDailySafe = free / effectiveDays;
    dailySafe = Math.floor(rawDailySafe * 100) / 100;
    if (dailySafe < 0) dailySafe = 0;

    if (dailySafe < avgDailySpend) {
      status = "tight";
      cutPerDay = Math.round((avgDailySpend - dailySafe) * 100) / 100;
      if (cutPerDay < 0) cutPerDay = 0;
    } else {
      status = "ok";
      cutPerDay = 0;
    }
  }

  return {
    free,
    dailySafe,
    status,
    shortBy,
    cutPerDay,
  };
}
