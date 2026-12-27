export type Txn = { amount: number; at: string }; // + income, - spend; ISO
export type Gap = {
  gap: number;
  direction: "more" | "less" | "none";
  question: string | null;
};

function toCents(x: number): number {
  return Math.round(x * 100);
}

function fromCents(c: number): number {
  return Number((c / 100).toFixed(2));
}

/** Convert a number (absolute value) to Arabic‑Indic string with up to two decimals.
 *  Whole numbers have no decimal part, otherwise exactly two decimal digits are shown.
 *  Decimal separator is Arabic "٫".
 */
function formatArabic(num: number): string {
  const arabicDigits = ["٠","١","٢","٣","٤","٥","٦","٧","٨","٩"];
  const isWhole = Number.isInteger(num);
  const parts = isWhole
    ? [num.toString()]
    : num.toFixed(2).split(".");
  const mapDigits = (s: string) => s.split("").map(d => arabicDigits[Number(d)]).join("");
  const intPart = mapDigits(parts[0]);
  if (isWhole) return intPart;
  const fracPart = mapDigits(parts[1]);
  return `${intPart}٫${fracPart}`;
}

/** Pure function that calculates the unexplained gap between expected and actual balance. */
export function unexplainedGap(
  balanceBefore: number,
  balanceNow: number,
  txns: Txn[],
  since: string,
  tolerance = 5,
): Gap {
  const beforeC = toCents(balanceBefore);
  const nowC = toCents(balanceNow);
  const sumC = txns.reduce((acc, t) => {
    if (t.at >= since) {
      return acc + toCents(t.amount);
    }
    return acc;
  }, 0);
  const expectedC = beforeC + sumC;
  const gapC = nowC - expectedC;
  const gap = fromCents(gapC);
  const absGapC = Math.abs(gapC);
  if (absGapC <= toCents(tolerance)) {
    return { gap, direction: "none", question: null };
  }
  const formatted = formatArabic(fromCents(absGapC));
  if (gapC > 0) {
    return {
      gap,
      direction: "more",
      question: `فيه ${formatted} زيادة في الرصيد مش متسجلة، جت منين؟`,
    };
  } else {
    return {
      gap,
      direction: "less",
      question: `فيه ${formatted} ناقصة من الرصيد مش متسجلة، اتصرفت في إيه؟`,
    };
  }
}
