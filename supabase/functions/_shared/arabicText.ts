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

// U+2066..U+2069 (directional isolates), U+202A..U+202E (embeddings/overrides), U+200E/U+200F
// (LRM/RLM). Stripped from stored names before they're re-emitted.
const BIDI_CONTROLS = /[⁦-⁩‪-‮‎‏]/g;

/**
 * Names as stored are not display-safe. Two separate problems, both seen in real rows:
 *
 * 1. Trailing/leading whitespace ("كريم ", "كونكور ") — the app writes them unstripped,
 *    and a trailing space before a following ":" or "(" changes where the bidi algorithm
 *    puts the punctuation.
 * 2. Any bidi control character already inside the stored string, which would leak out and
 *    re-order the *rest* of the message around it.
 *
 * Neither is a UTF-16 encoding fault — the bytes in the database are correct Arabic. What
 * users reported as corrupted medicine names ("وكريميم.") is the Unicode bidirectional
 * algorithm reordering an Arabic name against the neutral characters around it (digits,
 * ":", "(", "-"). [isolate] is the actual fix for that; this is the cleanup that has to
 * happen first.
 */
export function sanitizeName(raw: string | null | undefined): string {
  return (raw ?? "").replace(BIDI_CONTROLS, "").replace(/\s+/g, " ").trim();
}

/**
 * Wraps a value in FIRST STRONG ISOLATE / POP DIRECTIONAL ISOLATE so its direction is
 * resolved on its own and it cannot re-order against the surrounding text. This is what
 * stops "متبقي 0 قرص" and an Arabic drug name from visually interleaving into nonsense in
 * the Telegram client.
 *
 * Applied to user-visible message text only, never to the prompt sections — a model reads
 * the characters, so isolates there are pure noise.
 */
export function isolate(value: string | number): string {
  return `⁨${value}⁩`;
}
