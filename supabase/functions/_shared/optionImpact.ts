export type Option = { id: string; label: string; cost: number; minutesMoved: number; peopleAffected: number };
export type Rated = { id: string; label: string; line: string; best: boolean };

function toArabicDigits(num: number): string {
  const str = Math.round(num).toString();
  const arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return str.replace(/\d/g, (d) => arabicDigits[Number(d)]);
}

function getScore(option: Option): number {
  return option.cost + option.minutesMoved * 0.5 + option.peopleAffected * 20;
}

function formatLine(option: Option, budgetLeft: number): string {
  let costPart = option.cost === 0
    ? "من غير تكلفة"
    : `${toArabicDigits(option.cost)} من الميزانية`;

  if (option.cost > budgetLeft) {
    costPart += " (أكتر من المتبقي)";
  }

  let timePart: string;
  if (option.minutesMoved === 0) {
    timePart = "الجدول زي ما هو";
  } else if (option.minutesMoved < 60) {
    timePart = `تأجيل ${toArabicDigits(option.minutesMoved)} دقيقة`;
  } else {
    const hours = Math.round(option.minutesMoved / 60);
    timePart = `تأجيل ${toArabicDigits(hours)} ساعة`;
  }

  return `${costPart}، ${timePart}`;
}

export function optionImpact(options: Option[], budgetLeft: number): Rated[] {
  const affordable = options.filter((o) => o.cost <= budgetLeft);

  let bestOption: Option | null = null;
  if (affordable.length > 0) {
    const sorted = [...affordable].sort((a, b) => {
      const scoreA = getScore(a);
      const scoreB = getScore(b);
      if (scoreA !== scoreB) return scoreA - scoreB;
      if (a.cost !== b.cost) return a.cost - b.cost;
      return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
    });
    bestOption = sorted[0];
  }

  return options.map((option) => ({
    id: option.id,
    label: option.label,
    line: formatLine(option, budgetLeft),
    best: option === bestOption,
  }));
}
