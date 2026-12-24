// One wording for days, dates and money in the sentences the rules write themselves
// (zad-brain/systemAnswers.ts, dailyCards.ts, staff.ts): «يومين», «5 يناير», «700 جنيه».

export const daysText = (n: number) => n === 1 ? "يوم واحد" : n === 2 ? "يومين" : n <= 10 ? `${n} أيام` : `${n} يوم`;

/** «2030-01-05» → «5 يناير». */
export const dayName = (iso: string) =>
  new Date(`${iso.slice(0, 10)}T00:00:00Z`).toLocaleDateString("ar-EG-u-nu-latn", { timeZone: "UTC", day: "numeric", month: "long" });

export const CURRENCY_WORD: Record<string, string> = {
  EGP: "جنيه", SAR: "ريال", AED: "درهم", KWD: "دينار", QAR: "ريال", BHD: "دينار", OMR: "ريال", JOD: "دينار", TRY: "ليرة",
  USD: "دولار", EUR: "يورو", GBP: "استرليني",
};

export type Money = (n: number) => string;
/** An unknown currency is left out, never guessed. */
export function moneyIn(currency: unknown): Money {
  const code = typeof currency === "string" && currency !== "غير معروف" ? currency : "";
  return (n) => `${n.toLocaleString("en-US", { maximumFractionDigits: 2 })}${code ? ` ${CURRENCY_WORD[code] ?? code}` : ""}`;
}
