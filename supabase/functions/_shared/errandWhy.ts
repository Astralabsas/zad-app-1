import { outcomeWhy } from "./outcomeWhy.ts";

export interface RunnerCandidate {
  userId: string;
  alias: string | null;
  isMinor: boolean; // explicit Child Mode only; caller decides
  canRun: boolean; // capability: false = cannot do errands (e.g. no mobility). Excluded.
  awayUntilIso?: string | null; // busy/away until this time. Excluded if later than now.
  passesNearShopAtIso?: string | null; // ONLY filled by caller when the person consented to share route. Never infer.
  openErrands: number; // errands currently accepted and not done
  doneLast7d: number; // errands finished in the last 7 days (fairness)
  declinedSameItem30d: number; // times this person declined an errand for the same item in 30 days
  prefersNotErrands?: boolean; // person said they prefer not to get errands
  outcome?: { offered: number; accepted: number; done: number; medianMinutesToDone: number | null }; // real zad_errand_log outcomes, last 30 days
  holdsDomain?: boolean; // holds the household responsibility for this errand's domain (zad_family_responsibilities)
}

export interface RunnerPick {
  userId: string;
  why: string;
  score: number;
}

export function pickRunner(
  cands: RunnerCandidate[],
  senderId: string,
  nowIso: string,
  tz = "UTC",
): RunnerPick | null {
  const nowMs = new Date(nowIso).getTime();
  const sixHoursMs = 6 * 60 * 60 * 1000;

  const eligible = cands
    .map((cand, originalIndex) => ({ cand, originalIndex }))
    .filter(({ cand }) => {
      if (cand.userId === senderId) return false;
      if (cand.isMinor) return false;
      if (!cand.canRun) return false;
      if (cand.awayUntilIso) {
        const awayMs = new Date(cand.awayUntilIso).getTime();
        if (awayMs > nowMs) return false;
      }
      return true;
    });

  if (eligible.length === 0) {
    return null;
  }

  const scored = eligible.map(({ cand, originalIndex }) => {
    let passesNearWithin6h = false;
    let passMs = Infinity;

    if (cand.passesNearShopAtIso) {
      const pMs = new Date(cand.passesNearShopAtIso).getTime();
      if (pMs >= nowMs && pMs <= nowMs + sixHoursMs) {
        passesNearWithin6h = true;
        passMs = pMs;
      }
    }

    const score = cand.openErrands * 3 +
      cand.doneLast7d * 1 +
      cand.declinedSameItem30d * 4 +
      (cand.prefersNotErrands ? 5 : 0) -
      (passesNearWithin6h ? 6 : 0) -
      (cand.holdsDomain ? 5 : 0) -
      (cand.outcome && outcomeWhy("x", cand.outcome) ? 2 : 0);

    return {
      cand,
      originalIndex,
      score,
      passesNearWithin6h,
      passMs,
    };
  });

  scored.sort((a, b) => {
    if (a.score !== b.score) {
      return a.score - b.score;
    }
    if (a.passMs !== b.passMs) {
      return a.passMs - b.passMs;
    }
    return a.originalIndex - b.originalIndex;
  });

  const winner = scored[0];
  const alias = winner.cand.alias || "فرد من العيلة";

  let why: string;
  if (winner.passesNearWithin6h && winner.cand.passesNearShopAtIso) {
    const timeStr = new Intl.DateTimeFormat("en-GB", {
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
      timeZone: tz,
    }).format(new Date(winner.cand.passesNearShopAtIso));

    // صيغة من غير تذكير ولا تأنيث: الاسم مابيقولش النوع.
    why = `طريق ${alias} جنب المحل الساعة ${timeStr}، فمش مشوار زيادة`;
  } else if (winner.cand.holdsDomain) {
    why = `المشتريات دي مسؤولية ${alias} في البيت`;
  } else if (winner.cand.outcome && outcomeWhy(alias, winner.cand.outcome)) {
    why = outcomeWhy(alias, winner.cand.outcome)!;
  } else {
    const minOpenErrands = Math.min(...scored.map((s) => s.cand.openErrands));
    if (winner.cand.openErrands === minOpenErrands) {
      why = `طلبات ${alias} المفتوحة هي الأقل (${winner.cand.openErrands})`;
    } else {
      why = `${alias} الأنسب دلوقتي عشان الطلبات تتوزع بالعدل`;
    }
  }

  return {
    userId: winner.cand.userId,
    why,
    score: winner.score,
  };
}

/** «حد يجيب عيش»، «هات رز وانت جاي»: حد من البيت مطلوب منه يجيب حاجة. صريحة، فقايمة الشرا مابتتعرضش معاها. نص متطبّع (plainAr). */
export const ERRAND_SOMEONE = /(^|\s)حد\s+[يت]?(جيب|شتري|نزل)|(^|\s)[يت]?(جيب|هات)\S*\s.{0,40}(راجع|جاي|نازل)|^(?!.*(كارت|بطاقه|فيزا|حساب))(هات|جيب|اشتري)\s+.{1,40}?\sبـ?\s?[0-9٠-٩]/;
/** «محتاجين لبن»، «ناقصنا سكر» أو ERRAND_SOMEONE: طلب للبيت من غير اسم. الأداة بتتعرض عليه، وزاد بتختار مين يروح. */
export const ERRAND_ASK = new RegExp(`(^|\\s)(محتاجين|ناقصنا)\\s+\\S|${ERRAND_SOMEONE.source}`);
