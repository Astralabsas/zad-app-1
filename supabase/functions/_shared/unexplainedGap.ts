export type Txn = { amount: number; at: string }; // + income, - spend; ISO
export type Gap = { gap: number; direction: "more" | "less" | "none"; question: string | null };

function formatArabic(absGapCents: number): string {
  const isWhole = absGapCents % 100 === 0;
  const numStr = isWhole
    ? (absGapCents / 100).toString()
    : (absGapCents / 100).toFixed(2);
  const arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return numStr
    .replace(/\./g, "٫")
    .replace(/\d/g, (d) => arabicDigits[Number(d)]);
}

export function unexplainedGap(
  balanceBefore: number,
  balanceNow: number,
  txns: Txn[],
  since: string,
  tolerance = 5,
): Gap {
  const beforeCents = Math.round(balanceBefore * 100);
  const nowCents = Math.round(balanceNow * 100);

  let sumCents = 0;
  for (const t of txns) {
    if (Date.parse(t.at) >= Date.parse(since)) { // mixed ISO offsets break string compare
      sumCents += Math.round(t.amount * 100);
    }
  }

  const expectedCents = beforeCents + sumCents;
  const gapCents = nowCents - expectedCents;
  const gap = gapCents / 100;

  const absGapCents = Math.abs(gapCents);
  const toleranceCents = Math.round(tolerance * 100);

  if (absGapCents <= toleranceCents) {
    return { gap, direction: "none", question: null };
  }

  const gStr = formatArabic(absGapCents);

  if (gapCents > 0) {
    return {
      gap,
      direction: "more",
      question: `فيه ${gStr} زيادة في الرصيد مش متسجلة، جت منين؟`,
    };
  } else {
    return {
      gap,
      direction: "less",
      question: `فيه ${gStr} ناقصة من الرصيد مش متسجلة، اتصرفت في إيه؟`,
    };
  }
}
