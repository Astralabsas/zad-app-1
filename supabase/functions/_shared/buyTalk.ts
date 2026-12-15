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
      lines: ["هذا لا يحتاج مالاً."],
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
    ? `لو اشتريته اليوم يبقى معك ${toArabicDigits(afterFreeCents / 100)}.`
    : `لو اشتريته اليوم ستكون ناقصاً ${toArabicDigits(afterFreeCents / 100)}.`;

  let line2: string;
  if (verdict === "now") {
    line2 = `ويبقى فوق حد الطوارئ (${toArabicDigits(emergencyMinCents / 100)}).`;
  } else if (verdict === "wait") {
    line2 = `لو وفّرت ${toArabicDigits(monthlySavingCents / 100)} في الشهر تصل إليه في ${toArabicDigits(monthsToSave!)} شهر.`;
  } else {
    line2 = "لا يوجد توفير شهري حالياً، فالأفضل تأجيله أو البحث عن بديل أرخص.";
  }

  return {
    verdict,
    monthsToSave,
    afterFree,
    lines: [line1, line2],
  };
}
