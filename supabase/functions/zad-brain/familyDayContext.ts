// Pure parser turning an answered agent_ask reply from a family member into private busy blocks
// for the family day plan (Decision Engine Row 1B). Raw reply text is never returned or exposed.
// Rule of safety: an hour or range counts only beside a word that says busy, and when the direction
// or question intent is unclear we return [] — a wrong block is worse than none.
import type { ProtectedLifeBlock } from "../_shared/familyAgentMesh.ts";
import { fold, normalizeDigits } from "./fastPath.ts";
import { plain } from "./familyQuestion.ts";

const DAY_MS = 86_400_000;
const PART = "(الصبح|صباحا|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|مساء)";
const COMMITMENT =
  "(?:شغل|دوام|ميعاد|معاد|موعد|اجتماع|امتحان|محاضره|دكتور|كشف|عياده|مقابله|كورس|تمرين|مشوار|التزام|سفر|زياره)";

/** Explicit phrases meaning the person is busy or unable. Bare «عندي»/«ورايا» never count. */
const BUSY_PHRASE = new RegExp(
  "(?:^| )(?:" +
    "(?:مش|مو|موب) (?:فاضي|فاضيه|متاح|متاحه|موجود|موجوده)|" +
    "مشغول|مشغوله|" +
    "مقدرش|ماقدرش|مااقدرش|ما اقدر|ما بقدر|مش هقدر|مبقدر|" +
    "ماينفعش|ما ينفعش|مينفعش|ماينفع|ما ينفع|" +
    "صعب|مستحيل|" +
    `(?:عندي|ورايا|وراه|وراها|عنده|عندها) (?:ال)?${COMMITMENT}` +
    ")(?= |$)",
);

/** Positive availability phrases that cancel a busy match unless inverted with غير/إلا. */
const POSITIVE_FREE =
  /(?:^| )(?:عندي وقت|فاضي|فاضيه|متاح|متاحه|موجود|موجوده|خلاص (?:هعدي|هروح|هجيب|هاخد|هوصل)|هعدي|هروح|هجيب)(?= |$)/;

const INVERTED_ONLY_FREE =
  /(?:^| )(?:مش|مو|موب) (?:فاضي|فاضيه|متاح|متاحه|موجود|موجوده) (?:غير|الا)(?= |$)/;

const BARE_REFUSAL =
  /^(?:لا|لاء|no|اسف|اسفه|للاسف)(?: (?:والله|معلش|معليش|النهارده|اليوم|بكره|بكرا|باجر|غدا))?$/;

const ASKS_AVAIL =
  /(?:^| )(?:فاضي|فاضيه|متفرغ|متفرغه|موجود|موجوده|متاح|متاحه|تقدر|تقدري|يقدر|تقدروا|ينفع|تنفع|ممكن|تروح|تروحي|تيجي|تجي|تعدي|تجيب|تجيبي|تاخد|تاخدي|توصل|توصلي|تستن[ييا]?|تكون|تكوني)(?= |$)/;

const WEEKDAYS = ["الاحد|الحد", "الاتنين|الاثنين", "التلات|الثلاثاء", "الاربع|الاربعاء", "الخميس", "الجمعه", "السبت"];

const SPOKEN_HOURS: ReadonlyArray<readonly [string, string]> = [
  ["اثناعش|اتناشر|اثناشر|اثني عشر|اثنا عشر", "12"],
  ["احدعش|حداشر|احداشر|احد عشر", "11"],
  ["عشره|عشر", "10"],
  ["تسعه|تسع", "9"],
  ["تمانيه|ثمانيه|ثمان|تمن", "8"],
  ["سبعه|سبع", "7"],
  ["سته|ست", "6"],
  ["خمسه|خمس", "5"],
  ["اربعه|اربع", "4"],
  ["تلاته|ثلاثه|تلات|ثلاث", "3"],
  ["اتنين|اثنين", "2"],
  ["واحده|واحد", "1"],
];
const TIME_PREP = "(?:قبل|بعد|لحد|لغايه|الي|حتي|لين|من|الساعه|ساعه|للساعه|ل)";
const SPOKEN_HOUR_RE = new RegExp(
  `(${TIME_PREP} )(${SPOKEN_HOURS.map(([pat]) => pat).join("|")})(?= |$)`,
  "g",
);

const RANGE_RE = new RegExp(
  `من (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})? ?(?:لحد|لغايه|الي|حتي|لين|ل) ?(?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const UNTIL_RE = new RegExp(
  `(?:(?:قبل|لحد|لغايه|الي|حتي|لين) (?:الساعه )?|للساعه )(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const FROM_RE = new RegExp(
  `(?:بعد|من) (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const SINGLE_RE = new RegExp(
  `(?<!(?:قبل|لحد|لغايه|الي|حتي|لين|بعد|من|للساعه) )(?:الساعه|ساعه) (\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const PERIOD_RE = new RegExp(`(?:^| )${PART}(?: بس)?(?= |$)`);

/** Keeps colons for HH:MM, drops tatweel without splitting «لـ2», and normalizes spoken hours only after time prepositions. */
const normKeepTime = (s: string): string => {
  const cleaned = fold(normalizeDigits(s))
    .replace(/\u0640/g, "")
    .replace(/[^\p{L}\p{N}:\s]/gu, " ")
    .replace(/ء(?=\s|$)/g, "")
    .replace(/\s+/g, " ")
    .trim();
  return cleaned.replace(SPOKEN_HOUR_RE, (_, prep: string, word: string) => {
    const hit = SPOKEN_HOURS.find(([pat]) => new RegExp(`^(?:${pat})$`).test(word));
    return hit ? `${prep}${hit[1]}` : `${prep}${word}`;
  });
};

const hour24 = (h: number, part: string): number =>
  /^صباحا|^الصبح/.test(part)
    ? h % 12
    : /الضهر|الظهر/.test(part)
    ? (h >= 10 ? h : h + 12)
    : (h % 12) + (h % 12 < 5 && /ليل/.test(part) ? 24 : 12);

const daytimeHour = (h: number): number => h >= 7 && h <= 12 ? h : h >= 1 && h <= 6 ? h + 12 : h;

const resolveHour = (h: number, m: number, part: string): number | null => {
  if (h > 24 || m >= 60) return null;
  const resolved = part ? hour24(h, part) : h > 12 ? h : daytimeHour(h);
  const total = resolved * 60 + m;
  return total >= 0 && total <= 1440 ? total : null;
};

const resolveRange = (r: RegExpExecArray): { startMin: number; endMin: number } | null => {
  const h1 = Number(r[1]), m1 = Number(r[2] ?? 0), p1 = r[3] ?? "";
  const h2 = Number(r[4]), m2 = Number(r[5] ?? 0), p2 = r[6] ?? "";
  if (h1 > 24 || h2 > 24 || m1 >= 60 || m2 >= 60) return null;
  const endH = p2 ? hour24(h2, p2) : h2 > 12 ? h2 : daytimeHour(h2);
  const startH = p1
    ? hour24(h1, p1)
    : h1 > 12
    ? h1
    : p2 && (h1 % 12) + 12 < endH
    ? (h1 % 12) + 12
    : p2 || (h1 % 12) >= 7
    ? (h1 % 12 || 12)
    : (h1 % 12) + 12;
  const startMin = startH * 60 + m1;
  let endMin = endH * 60 + m2;
  if (!p2 && endMin <= startMin && h2 <= 12) endMin += 12 * 60;
  if (startMin < 0 || startMin >= 1440 || endMin <= startMin) return null;
  return { startMin, endMin: Math.min(1440, endMin) };
};

const addDaysIso = (isoDay: string, days: number): string =>
  new Date(Date.parse(`${isoDay}T12:00:00Z`) + days * DAY_MS).toISOString().slice(0, 10);

function dayInText(text: string, baseDay: string): string | null {
  const p = plain(text);
  if (!p) return null;
  if (/(?:^| )بعد (?:بكره|بكرا|باجر|غدا?)(?= |$)/.test(p)) return addDaysIso(baseDay, 2);
  if (/(?:^| )(?:بكره|بكرا|باجر|غدا?)(?= |$)/.test(p)) return addDaysIso(baseDay, 1);
  if (/(?:^| )(?:النهارده|اليوم)(?= |$)/.test(p)) return baseDay;
  const baseDow = new Date(Date.parse(`${baseDay}T12:00:00Z`)).getUTCDay();
  const idx = WEEKDAYS.findIndex((d) => new RegExp(`(?:^| )(?:يوم )?(?:${d})(?= |$)`).test(p));
  if (idx >= 0) return addDaysIso(baseDay, (idx - baseDow + 7) % 7);
  return null;
}

/** True when the question asked whether the member is free or able to do something. */
export function asksAvailability(question: string | null | undefined): boolean {
  const p = plain(String(question ?? ""));
  return !!p && ASKS_AVAIL.test(p);
}

/** Picks the day a reply refers to: reply text, else question text, else the day it was asked. */
export function replyTargetDay(
  answer: string,
  question: string | null | undefined,
  askedDay: string | undefined,
): string | null {
  if (!askedDay || !/^\d{4}-\d{2}-\d{2}$/.test(askedDay)) return null;
  return dayInText(answer, askedDay) ?? dayInText(String(question ?? ""), askedDay) ?? askedDay;
}

/**
 * Extracts private busy blocks from a relative's `agent_ask` reply.
 * Returns `[]` when the reply refers to another day, shows positive availability,
 * lacks a clear busy cue, or is a bare «لا» to a non-availability question.
 */
export function busyFromAskReply(
  status: string,
  answer: string,
  ctx?: { question?: string | null; planDay?: string; askedDay?: string },
): ProtectedLifeBlock[] {
  const raw = String(answer ?? "").trim();
  const p = plain(raw);
  const t = normKeepTime(raw);
  const declined = status === "declined";

  if (ctx?.planDay) {
    const targetDay = replyTargetDay(raw, ctx.question, ctx.askedDay);
    if (targetDay && targetDay !== ctx.planDay) return [];
  }

  // 1. Inverted "not free except from H1 to H2" -> busy all day OUTSIDE [H1, H2].
  if (INVERTED_ONLY_FREE.test(p)) {
    const r = RANGE_RE.exec(t);
    const span = r && resolveRange(r);
    if (!span) return [];
    const blocks: ProtectedLifeBlock[] = [];
    if (span.startMin > 0) blocks.push({ startMin: 0, endMin: span.startMin, reason: "quiet" });
    if (span.endMin < 1440) blocks.push({ startMin: span.endMin, endMin: 1440, reason: "quiet" });
    return blocks;
  }

  const hasBusyPhrase = BUSY_PHRASE.test(p);

  // If the sentence states positive availability with no busy phrase, never block.
  if (!hasBusyPhrase && POSITIVE_FREE.test(p)) return [];

  if (hasBusyPhrase && t) {
    // 2. Busy range: من H1 لـ/لين/لحد H2
    const r = RANGE_RE.exec(t);
    if (r) {
      const span = resolveRange(r);
      return span ? [{ ...span, reason: "quiet" }] : [];
    }

    // 3. Busy until hour: قبل / لحد / لغاية / إلى / حتى / لين / للساعة H
    const u = UNTIL_RE.exec(t);
    if (u) {
      const endMin = resolveHour(Number(u[1]), Number(u[2] ?? 0), u[3] ?? "");
      return endMin !== null && endMin > 0 ? [{ startMin: 0, endMin, reason: "quiet" }] : [];
    }

    // 4. Busy from/after hour until end of day: بعد / من (الساعة) H
    const f = FROM_RE.exec(t);
    if (f) {
      const startMin = resolveHour(Number(f[1]), Number(f[2] ?? 0), f[3] ?? "");
      return startMin !== null && startMin < 1440 ? [{ startMin, endMin: 1440, reason: "quiet" }] : [];
    }

    // 5. Single busy hour: الساعة H -> 60-minute block
    const s = SINGLE_RE.exec(t);
    if (s) {
      const startMin = resolveHour(Number(s[1]), Number(s[2] ?? 0), s[3] ?? "");
      return startMin !== null && startMin < 1440
        ? [{ startMin, endMin: Math.min(1440, startMin + 60), reason: "quiet" }]
        : [];
    }

    // 6. Busy time-of-day period: الصبح / الظهر / العصر / بالليل
    const per = PERIOD_RE.exec(t);
    if (per) {
      const word = per[1];
      if (/^صباحا|^الصبح/.test(word)) return [{ startMin: 480, endMin: 720, reason: "quiet" }];
      if (/الضهر|الظهر/.test(word)) return [{ startMin: 720, endMin: 900, reason: "quiet" }];
      if (/العصر/.test(word)) return [{ startMin: 900, endMin: 1080, reason: "quiet" }];
      return [{ startMin: 1080, endMin: 1440, reason: "quiet" }];
    }

    // 7a. Explicit busy/unable phrase with no time window -> whole day.
    return [{ startMin: 0, endMin: 1440, reason: "rest" }];
  }

  // 7b. Bare refusal or declined status counts ONLY when the question asked about availability.
  if (declined || BARE_REFUSAL.test(p)) {
    const qOk = ctx?.question !== undefined ? asksAvailability(ctx.question) : declined;
    return qOk ? [{ startMin: 0, endMin: 1440, reason: "rest" }] : [];
  }

  return [];
}
