export type Bought = {
  item: string;
  boughtAt: string; // ISO
  byMember: string | null;
  perishDays: number;
};

export type Used = {
  item: string;
  at: string; // ISO
};

export type Ask = {
  item: string;
  question: string;
  daysSince: number;
};

function normalize(str: string): string {
  return str.trim().toLowerCase();
}

function arabicIndic(num: number): string {
  const digits = ["٠","١","٢","٣","٤","٥","٦","٧","٨","٩"];
  return String(num).split("").map(c => {
    const d = Number(c);
    return isNaN(d) ? c : digits[d];
  }).join("");
}

export function stockAsk(
  bought: Bought[],
  used: Used[],
  now: string,
  asked: string[],
): Ask | null {
  const nowMs = Date.parse(now);
  if (isNaN(nowMs)) return null;

  const askedSet = new Set(asked.map(normalize));

  // group used by normalized item for quick lookup
  const usedMap = new Map<string, number[]>(); // store used timestamps
  for (const u of used) {
    const key = normalize(u.item);
    const ts = Date.parse(u.at);
    if (isNaN(ts)) continue;
    if (!usedMap.has(key)) usedMap.set(key, []);
    usedMap.get(key)!.push(ts);
  }

  // find latest purchase per item
  const latestMap = new Map<string, Bought>();
  for (const b of bought) {
    const key = normalize(b.item);
    const ts = Date.parse(b.boughtAt);
    if (isNaN(ts)) continue;
    const existing = latestMap.get(key);
    if (!existing || Date.parse(existing.boughtAt) < ts) {
      latestMap.set(key, b);
    }
  }

  const candidates: {
    bought: Bought;
    daysSince: number;
    overdue: number;
  }[] = [];

  for (const [key, b] of latestMap.entries()) {
    if (askedSet.has(key)) continue;

    const boughtTs = Date.parse(b.boughtAt);
    const daysSince = Math.floor((nowMs - boughtTs) / 86400000);
    if (daysSince < b.perishDays) continue;

    // check if any used at >= boughtAt
    const usedTimes = usedMap.get(key) ?? [];
    const hasUsed = usedTimes.some(t => t >= boughtTs);
    if (hasUsed) continue;

    const overdue = daysSince - b.perishDays;
    candidates.push({ bought: b, daysSince, overdue });
  }

  if (candidates.length === 0) return null;

  candidates.sort((a, b) => {
    if (b.overdue !== a.overdue) return b.overdue - a.overdue;
    const aTs = Date.parse(a.bought.boughtAt);
    const bTs = Date.parse(b.bought.boughtAt);
    if (aTs !== bTs) return aTs - bTs; // earlier boughtAt first
    const aItem = a.bought.item.trim().toLowerCase();
    const bItem = b.bought.item.trim().toLowerCase();
    return aItem < bItem ? -1 : aItem > bItem ? 1 : 0;
  });

  const chosen = candidates[0];
  const item = chosen.bought.item;
  const daysArabic = arabicIndic(chosen.daysSince);
  const base = `${item} اللي `;
  const question = chosen.bought.byMember
    ? `${base}${chosen.bought.byMember} جابه من ${daysArabic} يوم اتستعمل؟`
    : `${base}اتشرى من ${daysArabic} يوم اتستعمل؟`;

  return {
    item,
    question,
    daysSince: chosen.daysSince,
  };
}
