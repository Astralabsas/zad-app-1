export function approvalHeadroom(
  amount: number,
  money: {
    available: number | null;
    daily_left: number | null;
    days_left: number | null;
    currency: string | null;
  },
): { line: string; tight: boolean } | null {
  if (!Number.isFinite(amount) || amount <= 0 || money.available === null) {
    return null;
  }

  const after = Math.round((money.available - amount) * 100) / 100;
  const tight = after < 0 ||
    (money.daily_left !== null && amount > money.daily_left);

  const cur = money.currency ?? "";
  let line = "";

  if (after < 0) {
    line = `المبلغ ده أكتر من المتاح بـ${-after} ${cur}`;
  } else if (money.days_left !== null && money.days_left > 0) {
    line = `بعد الشرا يفضل ${after} ${cur} لـ${money.days_left} يوم`;
  } else {
    line = `بعد الشرا يفضل ${after} ${cur}`;
  }

  return {
    line: line.replace(/\s+/g, " ").trim(),
    tight,
  };
}
