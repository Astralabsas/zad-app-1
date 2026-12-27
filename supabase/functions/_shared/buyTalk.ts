export type Money = { free: number; monthlySaving: number; emergencyMin: number };
export type BuyView = {
  verdict: "now" | "wait" | "stretch";
  monthsToSave: number | null;
  afterFree: number;
  lines: string[];
};

function toArabicIndic(num: number): string {
  const map = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num).replace(/[0-9]/g, (d) => map[Number(d)]);
}

export function buyTalk(price: number, m: Money): BuyView {
  // work in cents
  const priceC = Math.round(price * 100);
  const freeC = Math.round(m.free * 100);
  const savingC = Math.round(m.monthlySaving * 100);
  const emergC = Math.round(m.emergencyMin * 100);

  // price <= 0 special case
  if (priceC <= 0) {
    return {
      verdict: "now",
      monthsToSave: null,
      afterFree: Number((freeC / 100).toFixed(2)),
      lines: ["ده مش محتاج فلوس."],
    };
  }

  const afterFreeC = freeC - priceC;
  const afterFree = Number((afterFreeC / 100).toFixed(2));

  let verdict: "now" | "wait" | "stretch";
  let monthsToSave: number | null = null;

  if (afterFreeC >= emergC) {
    verdict = "now";
  } else if (savingC > 0) {
    verdict = "wait";
    const neededC = priceC - (freeC - emergC);
    const rawMonths = Math.ceil(neededC / savingC);
    monthsToSave = rawMonths < 1 ? 1 : rawMonths;
  } else {
    verdict = "stretch";
  }

  // build lines
  const lines: string[] = [];

  // line 1
  if (afterFreeC >= 0) {
    const amt = toArabicIndic(Math.round(afterFree));
    lines.push(`لو اشتريته النهارده يفضل معاك ${amt}.`);
  } else {
    const amt = toArabicIndic(Math.abs(Math.round(afterFree)));
    lines.push(`لو اشتريته النهارده هتبقى ناقص ${amt}.`);
  }

  // verdict specific line
  if (verdict === "now") {
    const amt = toArabicIndic(Math.round(m.emergencyMin));
    lines.push(`ويفضل فوق حد الطوارئ (${amt}).`);
  } else if (verdict === "wait") {
    const saveAmt = toArabicIndic(Math.round(m.monthlySaving));
    const monthsAmt = toArabicIndic(monthsToSave as number);
    lines.push(`لو حوّشت ${saveAmt} في الشهر توصله في ${monthsAmt} شهر.`);
  } else {
    lines.push(`مفيش توفير شهري دلوقتي، فالأحسن نأجله أو ندوّر على بديل أرخص.`);
  }

  return {
    verdict,
    monthsToSave,
    afterFree,
    lines,
  };
}
