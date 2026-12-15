export type Money = { free: number; monthlySaving: number; emergencyMin: number };
export type BuyView = { verdict: "now" | "wait" | "stretch"; monthsToSave: number | null; afterFree: number; lines: string[] };

const ARABIC_DIGITS = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];

function toArabicDigits(n: number): string {
  const rounded = Math.round(Math.abs(n));
  return String(rounded).replace(/\d/g, (d) => ARABIC_DIGITS[Number(d)]);
}

export function buyTalk(price: number, m: Money): BuyView {
  const priceCents = Math.round(price * 100);
  const freeCents = Math.round(m.free * 100);
  const monthlySavingCents = Math.round(m.monthlySaving * 100);
  const emergencyMinCents = Math.round(m.emergencyMin * 100);

  if (price <= 0) {
    return {
      verdict: "now",
      monthsToSave: null,
      afterFree: freeCents / 100,
      lines: ["ده مش محتاج فلوس."],
    };
  }

  const afterFreeCents = freeCents - priceCents;
  const afterFree = afterFreeCents / 100;

  let verdict: "now" | "wait" | "stretch";
  let monthsToSave: number | null = null;

  if (afterFreeCents >= emergencyMinCents) {
    verdict = "now";
  } else if (monthlySavingCents > 0) {
    verdict = "wait";
    const neededCents = priceCents - (freeCents - emergencyMinCents);
    const months = Math.ceil(neededCents / monthlySavingCents);
    monthsToSave = Math.max(1, months);
  } else {
    verdict = "stretch";
  }

  const line1 = afterFreeCents >= 0
    ? `لو اشتريته النهارده يفضل معاك ${toArabicDigits(afterFreeCents / 100)}.`
    : `لو اشتريته النهارده هتبقى ناقص ${toArabicDigits(afterFreeCents / 100)}.`;

  let line2: string;
  if (verdict === "now") {
    line2 = `ويفضل فوق حد الطوارئ (${toArabicDigits(emergencyMinCents / 100)}).`;
  } else if (verdict === "wait") {
    line2 = `لو حوّشت ${toArabicDigits(monthlySavingCents / 100)} في الشهر توصله في ${toArabicDigits(monthsToSave!)} شهر.`;
  } else {
    line2 = "مفيش توفير شهري دلوقتي، فالأحسن نأجله أو ندوّر على بديل أرخص.";
  }

  return {
    verdict,
    monthsToSave,
    afterFree,
    lines: [line1, line2],
  };
}
