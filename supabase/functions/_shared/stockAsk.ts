export type Bought = { item: string; boughtAt: string; byMember: string | null; perishDays: number }; // ISO
export type Used = { item: string; at: string };   // cooking or consumption logged, ISO
export type Ask = { item: string; question: string; daysSince: number };

function norm(s: string): string {
  return s.trim().toLowerCase();
}

function toArabicDigits(num: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num).replace(/\d/g, (d) => digits[Number(d)]);
}

export function stockAsk(
  bought: Bought[],
  used: Used[],
  now: string,
  asked: string[]
): Ask | null {
  if (bought.length === 0) {
    return null;
  }

  const askedNormSet = new Set(asked.map(norm));

  // Use the latest purchase per item
  const latestPerItem = new Map<string, Bought>();
  for (const b of bought) {
    const key = norm(b.item);
    const existing = latestPerItem.get(key);
    if (
      !existing ||
      new Date(b.boughtAt).getTime() > new Date(existing.boughtAt).getTime()
    ) {
      latestPerItem.set(key, b);
    }
  }

  const nowTime = new Date(now).getTime();

  type Candidate = {
    bought: Bought;
    daysSince: number;
    overdue: number;
  };

  const candidates: Candidate[] = [];

  for (const [key, b] of latestPerItem.entries()) {
    if (askedNormSet.has(key)) {
      continue;
    }

    const boughtTime = new Date(b.boughtAt).getTime();
    const isClosed = used.some(
      (u) => norm(u.item) === key && new Date(u.at).getTime() >= boughtTime
    );
    if (isClosed) {
      continue;
    }

    const daysSince = Math.floor((nowTime - boughtTime) / 86400000);
    if (daysSince < b.perishDays) {
      continue;
    }

    const overdue = daysSince - b.perishDays;
    candidates.push({ bought: b, daysSince, overdue });
  }

  if (candidates.length === 0) {
    return null;
  }

  candidates.sort((a, b) => {
    const overdueDiff = b.overdue - a.overdue;
    if (overdueDiff !== 0) return overdueDiff;

    const aTime = new Date(a.bought.boughtAt).getTime();
    const bTime = new Date(b.bought.boughtAt).getTime();
    const timeDiff = aTime - bTime;
    if (timeDiff !== 0) return timeDiff;

    return a.bought.item < b.bought.item ? -1 : a.bought.item > b.bought.item ? 1 : 0;
  });

  const winner = candidates[0];
  const dStr = toArabicDigits(winner.daysSince);
  const question = winner.bought.byMember != null
    ? `${winner.bought.item} اللي اشتراه ${winner.bought.byMember} من ${dStr} يوم استُخدم؟`
    : `${winner.bought.item} اللي اشتريته من ${dStr} يوم استُخدم؟`;

  return {
    item: winner.bought.item,
    question,
    daysSince: winner.daysSince,
  };
}
