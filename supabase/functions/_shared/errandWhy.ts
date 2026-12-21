// م١ الشريحة ١ سيناريو ٣: مين ينفذ الطلب وليه. shortcut: الساعة بتوقيت UTC، لازم تتحول لتوقيت البيت (zad_market_timezone) قبل التوصيل.
export interface RunnerCandidate {
  userId: string;
  alias: string | null;
  isMinor: boolean;
  awayUntilIso?: string | null;
  passesNearShopAtIso?: string | null;
  openErrands: number;
}

export function pickRunner(
  cands: RunnerCandidate[],
  senderId: string,
  nowIso: string,
): { userId: string; why: string } | null {
  const nowMs = new Date(nowIso).getTime();
  const sixHoursMs = 6 * 60 * 60 * 1000;

  const validCands = cands.filter((c) => {
    if (c.userId === senderId) return false;
    if (c.isMinor) return false;
    if (c.awayUntilIso) {
      const awayMs = new Date(c.awayUntilIso).getTime();
      if (awayMs > nowMs) return false;
    }
    return true;
  });

  if (validCands.length === 0) {
    return null;
  }

  let bestPassCandidate: { cand: RunnerCandidate; passMs: number } | null = null;

  for (const c of validCands) {
    if (c.passesNearShopAtIso) {
      const passMs = new Date(c.passesNearShopAtIso).getTime();
      if (passMs >= nowMs && passMs <= nowMs + sixHoursMs) {
        if (bestPassCandidate === null || passMs < bestPassCandidate.passMs) {
          bestPassCandidate = { cand: c, passMs };
        }
      }
    }
  }

  if (bestPassCandidate) {
    const c = bestPassCandidate.cand;
    const name = c.alias || "فرد من العيلة";
    const date = new Date(c.passesNearShopAtIso!);
    const hh = String(date.getUTCHours()).padStart(2, "0");
    const mm = String(date.getUTCMinutes()).padStart(2, "0");
    return {
      userId: c.userId,
      why: `«${name} معدّي جنب المحل الساعة ${hh}:${mm}، فمش مشوار زيادة»`,
    };
  }

  let bestErrandCand = validCands[0];
  for (let i = 1; i < validCands.length; i++) {
    if (validCands[i].openErrands < bestErrandCand.openErrands) {
      bestErrandCand = validCands[i];
    }
  }

  const name = bestErrandCand.alias || "فرد من العيلة";
  return {
    userId: bestErrandCand.userId,
    why: `«${name} عنده أقل طلبات مفتوحة (${bestErrandCand.openErrands})»`,
  };
}
