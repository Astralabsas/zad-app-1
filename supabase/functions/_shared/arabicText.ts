// One wording for days, dates and money in the sentences the rules write themselves
// (zad-brain/systemAnswers.ts, dailyCards.ts, staff.ts): «يومين», «5 يناير», «700 جنيه».

export const daysText = (n: number) => n === 1 ? "يوم واحد" : n === 2 ? "يومين" : n <= 10 ? `${n} أيام` : `${n} يوم`;

/** «2030-01-05» → «5 يناير». */
export const dayName = (iso: string) =>
  new Date(`${iso.slice(0, 10)}T00:00:00Z`).toLocaleDateString("ar-EG-u-nu-latn", { timeZone: "UTC", day: "numeric", month: "long" });

export const CURRENCY_WORD: Record<string, string> = {
  EGP: "جنيه", SAR: "ريال", AED: "درهم", KWD: "دينار", QAR: "ريال", BHD: "دينار", OMR: "ريال", JOD: "دينار",
  IQD: "دينار", LBP: "ليرة", MAD: "درهم", TND: "دينار", DZD: "دينار", LYD: "دينار", SYP: "ليرة", YER: "ريال", SDG: "جنيه",
  TRY: "ليرة", USD: "دولار", EUR: "يورو", GBP: "استرليني",
};

/** ISO currency code -> Arabic display word; passes already-localized labels through and drops unknown/blank. */
export function arabicCurrencyWord(currency: unknown): string {
  const raw = typeof currency === "string" ? currency.trim() : "";
  if (!raw || raw === "غير معروف") return "";
  return CURRENCY_WORD[raw.toUpperCase()] ?? raw;
}

const ARABIC_LETTER_RE = /[\u0600-\u06FF]/;
const NUMBER_WITH_ISO_RE = new RegExp(
  `([0-9٠-٩]+(?:[.,٫٬][0-9٠-٩]+)?)\\s+(${Object.keys(CURRENCY_WORD).join("|")})(?![A-Za-z0-9_])`,
  "g",
);

/** Replaces raw ISO currency codes after numbers with Arabic words in Arabic text (leaves EN/TR text untouched). */
export function localizeArabicCurrencies(text: string): string {
  if (!text || !ARABIC_LETTER_RE.test(text)) return text;
  return text.replace(NUMBER_WITH_ISO_RE, (_, num: string, code: string) => `${num} ${CURRENCY_WORD[code] ?? code}`);
}

export type Money = (n: number) => string;
/** An unknown currency is left out, never guessed. */
export function moneyIn(currency: unknown): Money {
  const word = arabicCurrencyWord(currency);
  return (n) => `${n.toLocaleString("en-US", { maximumFractionDigits: 2 })}${word ? ` ${word}` : ""}`;
}
