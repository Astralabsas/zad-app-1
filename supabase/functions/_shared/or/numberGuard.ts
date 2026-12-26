const NUMBER_RE = /[0-9٠-٩۰-۹]+(?:[٬,][0-9٠-٩۰-۹]+)*(?:[٫.][0-9٠-٩۰-۹]+)?/gu;
const DEFAULT_FREE = [0, 1, 2, 3, 7, 14, 24, 30, 100];

/** Currency words and signs, as they appear after digits are normalised. */
export const CURRENCY =
  "(?:جنيهات|جنيها|جنيه|ج\\.م|ريالات|ريال|ر\\.س|ر\\.ق|دراهم|درهم|دنانير|دينار|دولارات|دولار|يورو|ليرة|ليره|EGP|SAR|AED|USD|KWD|QAR|OMR|BHD|JOD|TRY|EUR|GBP|SR|LE|TL|pounds?|riyals?|dirhams?|dinars?|dollars?|[$£€₺])";

export function normalizeDigits(value: string): string {
  return value
    .replace(/[٠-٩]/g, (digit) => String(digit.charCodeAt(0) - 0x0660))
    .replace(/[۰-۹]/g, (digit) => String(digit.charCodeAt(0) - 0x06f0));
}

/** Extract numbers in reply order, accepting Western, Arabic-Indic, and Persian digits. */
export function extractNumbers(text: string): number[] {
  const numbers: number[] = [];
  for (const match of text.matchAll(NUMBER_RE)) {
    const start = match.index;
    if (start === undefined) continue;
    const raw = match[0];
    const before = text.slice(0, start);
    const after = text.slice(start + raw.length);

    // A standalone one-letter Arabic prefix (و ب ل ك ف), with or without a tatweel, introduces a number
    // (و٣٥، بـ٧٥); other letter-glued runs are identifiers.
    const letterBefore = /\p{L}$/u.test(before) && !/(?:^|[^\p{L}])[وبلكف]ـ?$/u.test(before) && !/[^\p{L}]ـ$|^ـ$/u.test(before);
    if (letterBefore || /^\p{L}/u.test(after)) continue;

    const normalized = normalizeDigits(raw).replace(/[٬,]/g, "").replace("٫", ".");
    numbers.push(Number(normalized));
  }
  return numbers;
}

export interface GuardResult {
  ok: boolean;
  unknown: number[];
}

/** Reject reply numbers that are neither naturally free nor close to an engine-provided number. */
export function checkNumbers(
  reply: string,
  allowed: readonly number[],
  opts?: { tolerance?: number; free?: readonly number[] },
): GuardResult {
  const tolerance = opts?.tolerance ?? 0.01;
  const free = opts?.free ?? DEFAULT_FREE;
  const unknown: number[] = [];

  for (const n of extractNumbers(reply)) {
    if (free.includes(n)) continue;
    const matched = allowed.some((a) => Math.abs(n - a) <= Math.max(tolerance * Math.abs(a), 0.5));
    if (!matched && !unknown.includes(n)) unknown.push(n);
  }
  return { ok: unknown.length === 0, unknown };
}

const AMOUNT = "\\d+(?:[,٬]\\d{3})*(?:[.٫]\\d+)?";
const TIMES = "(?:\\s*(?:ألفين|ألف|الف|آلاف|الاف|مليون|thousand|k(?![a-z])))?";
const RANGE = "(?:\\s*(?:-|‑|–|—|~|إلى|الى|ل|و|to|and)\\s*(?:حوالي\\s*)?";
const SIGN = "(?:[$£€₺]|(?<![a-z])(?:EGP|SAR|AED|USD|KWD|QAR|OMR|BHD|JOD|TRY|EUR|GBP))";
const AFTER = `(${AMOUNT})(${TIMES})${RANGE}(${AMOUNT})(${TIMES}))?\\s*${CURRENCY}(?![a-z])`;
const BEFORE = `${SIGN}\\s*(${AMOUNT})(${TIMES})${RANGE}(${AMOUNT})(${TIMES}))?`;

const times = (word: string | undefined): number =>
  !word?.trim() ? 1 : /مليون/.test(word) ? 1_000_000 : 1000;
const numberOf = (digits: string): number => Number(digits.replace(/[,٬]/g, "").replace("٫", "."));
// Markdown, tatweel and direction marks sit between a number and its currency.
const bare = (text: string): string => normalizeDigits(text).replace(/[*_ـ\u200e\u200f]/g, "");

/** Amounts of money written in [text]: a number next to a currency word or sign, both ends of a range. */
export function moneyAmounts(text: string): number[] {
  const found: number[] = [];
  const rest = bare(text).replace(new RegExp(BEFORE, "gi"), (_, a, am, b, bm) => {
    found.push(numberOf(a) * times(am), ...(b ? [numberOf(b) * times(bm)] : []));
    return " ";
  });
  for (const [, a, am, b, bm] of rest.matchAll(new RegExp(AFTER, "gi"))) {
    // «من ٣ لـ ١٠ آلاف»: the thousands belong to both ends.
    found.push(numberOf(a) * times(am || (b && numberOf(a) < numberOf(b) ? bm : "")), ...(b ? [numberOf(b) * times(bm)] : []));
  }
  return [...new Set(found)];
}

/** Every number in [text], also with its «ألف» or «مليون» applied: what a reply may repeat. */
export function statedNumbers(text: string): number[] {
  const t = bare(text);
  const scaled = [...t.matchAll(new RegExp(`(${AMOUNT})(${TIMES})`, "gi"))].flatMap(([, n, m]) =>
    m ? [numberOf(n), numberOf(n) * times(m)] : [numberOf(n)]
  );
  return [...scaled, ...(/ألفين|الفين/.test(t) ? [2000] : /(?<![ء-ي])(?:ب|و)?[أا]لف(?![ء-ي])/.test(t) ? [1000] : [])];
}

// A key or a value that names a record or a moment: its digits are not money.
const NOT_MONEY_KEY = /(?:^|_)(?:id|ids|uuid|date|time|at)$|(?:Id|At|Date|Time)$|^(?:date|time)_/;
const MONTH = "(?:يناير|فبراير|مارس|[أإا]بريل|مايو|يوني[وة]|يولي[وة]|[أا]غسطس|سبتمبر|[أا]كتوبر|نوفمبر|ديسمبر|" +
  "Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|June?|July?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)(?![a-zء-ي])";
const IDS_AND_DATES = new RegExp(
  [
    "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
    "\\d{4}-\\d{2}-\\d{2}(?:[T ]\\d{2}:\\d{2}(?::\\d{2}(?:\\.\\d+)?)?(?:Z|[+-]\\d{2}(?::?\\d{2})?)?)?",
    "\\d{1,2}:\\d{2}(?::\\d{2})?",
    "\\d{1,2}/\\d{1,2}(?:/\\d{2,4})?",
    `\\d{1,2}\\s+(?:من\\s+)?(?:شهر\\s+)?${MONTH}(?:\\s+20\\d{2})?`,
    `${MONTH}\\s+(?:\\d{1,2}(?!\\d)(?:,?\\s+20\\d{2})?|20\\d{2})`,
  ].join("|"),
  "gi",
);
const undated = (text: string): string => normalizeDigits(text).replace(IDS_AND_DATES, " ");

/** The texts and numbers of a source that may hold money; a JSON source is read by its fields. */
function moneyTexts(source: string): string[] {
  const walk = (value: unknown): string[] => {
    if (typeof value === "number") return [String(value)];
    if (typeof value === "string") return /^\s*[[{]/.test(value) ? moneyTexts(value) : [undated(value)];
    if (Array.isArray(value)) return value.flatMap(walk);
    if (!value || typeof value !== "object") return [];
    return Object.entries(value).flatMap(([key, v]) => NOT_MONEY_KEY.test(key) ? [] : walk(v));
  };
  try {
    return walk(JSON.parse(source));
  } catch {
    return [undated(source)];
  }
}

/** [known]: every number a reply may repeat. [amounts]: those that may also be added or divided. */
export function sourceNumbers(source: string): { known: number[]; amounts: number[] } {
  const texts = moneyTexts(source);
  const known = texts.flatMap(statedNumbers);
  return { known, amounts: [...texts.flatMap(moneyAmounts), ...known.filter((n) => n >= 100)] };
}

// «على ٨» is not a way people split money; every extra divisor lets one more invented number through.
const MONTHS = [2, 3, 4, 6, 12];
const near = (n: number, a: number): boolean => Math.abs(n - a) <= Math.max(0.01 * Math.abs(a), 1);

/**
 * Money in [reply] that is in none of [known] and is not a sum, a difference or a monthly share of two of [own]
 * (the customer's amounts and this turn's results; a whole snapshot would explain any number).
 */
export function unknownMoney(reply: string, known: readonly number[], own: readonly number[]): number[] {
  const base = [...new Set(own)].filter((n) => n > 0).slice(-60);
  const pairs = base.flatMap((a, i) => base.slice(i + 1).flatMap((b) => [a + b, Math.abs(a - b)]));
  const sums = [...base, ...pairs];
  const derived = (n: number): boolean =>
    sums.some((s) => near(n, s) || MONTHS.some((months) => near(n, s / months)));
  return moneyAmounts(reply).filter((n) => n > 0 && !known.some((a) => near(n, a)) && !derived(n));
}
