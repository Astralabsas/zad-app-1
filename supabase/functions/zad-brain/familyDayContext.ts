// Pure parser turning an answered agent_ask reply from a family member into private busy blocks
// for the family day plan (Decision Engine Row 1B). Raw reply text is never returned or exposed.
// Reuses `verdictOf` from familyQuestion.ts (read-only), splits replies into clauses, neutralizes
// negated busy words, inverts غير/إلا free windows, and applies both the question gate and day gate.
import type { ProtectedLifeBlock } from "../_shared/familyAgentMesh.ts";
import { fold, normalizeDigits } from "./fastPath.ts";
import { plain, verdictOf } from "./familyQuestion.ts";

const DAY_MS = 86_400_000;
const PART = "(الصبح|صباحا|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|مساء)";
const COMMITMENT =
  "(?:شغل|دوام|ميعاد|معاد|موعد|اجتماع|امتحان|محاضره|دكتور|كشف|عياده|مقابله|كورس|تمرين|مشوار|التزام|سفر|زياره)";

/** Words indicating a busy state or commitment (after neutralizing negations). */
const AT_COMMITMENT = new RegExp(
  `(?:^| )(?:(?:عندي|ورايا|وراه|وراها|عنده|عندها) (?:ال)?${COMMITMENT}|(?:في |ب)(?:ال)?(?:شغل|دوام|مكتب|عياده|مستشفي|جامعه|كليه|اجتماع|محاضره|كورس))(?= |$)`,
);

/** Gulf & Egyptian refusal/busy phrases not yet handled by verdictOf(). */
const EXTRA_REFUSAL =
  /(?:^| )(?:ماروم|ما اروم|ما يمديني|مايمديني|مب فاضي|مب فاضيه|مب متاح|مب متاحه|مب موجود|مب موجوده|ماقدر|ما اقدر|ما بقدر|مش هينفع|ماينفعش|ما ينفعش|مينفعش|مش هعرف|مش قادر|مش قادره|مو قادر|مو قادره|مب قادر|مب قادره|مش فاضي|مش فاضيه|مو فاضي|مو فاضيه|مشغول|مشغوله|مقدرش|ماقدرش|مااقدرش|مش هقدر|مبقدر|صعب|مستحيل)(?= |$)/;

/** Positive action/availability cues (used for yes-overrides-hourless-no). */
const POSITIVE_CUE =
  /(?:^| )(?:عندي وقت|فاضي|فاضيه|متاح|متاحه|موجود|موجوده|هعدي|هروح|هجيب|هاخد|هوصل|هحاول|ينفع|تنفع|خلاص)(?= |$)/;

/** Non-availability negations («لا مش عايزة لبن», «لا الدوا مش ناقص», «لا شكرا»). */
const NON_AVAIL_NO =
  /(?:^| )(?:(?:مش|مو|ما) (?:عايز|عايزه|عاوز|عاوزه|محتاج|محتاجه|ناقص|ناقصه|حابب|حابه|اريد|ابي|ابغي)|(?:لا|لاء) (?:شكرا|تسلم|يعطيك|مشكور|عادي|كله تمام))(?= |$)/;

const ASKS_AVAIL =
  /(?:^| )(?:فاضي|فاضيه|متفرغ|متفرغه|موجود|موجوده|متاح|متاحه|تقدر|تقدري|يقدر|تقدروا|ينفع|تنفع|ممكن|تروح|تروحي|تيجي|تجي|تعدي|تجيب|تجيبي|تاخد|تاخدي|توصل|توصلي|تستن[ييا]?|تكون|تكوني)(?= |$)/;

const WEEKDAYS = ["الاحد|الحد", "الاتنين|الاثنين", "التلات|الثلاثاء", "الاربع|الاربعاء", "الخميس", "الجمعه", "السبت"];
const DAY_TOKEN_RE = new RegExp(
  `(?:^| )(?:بعد (?:بكره|بكرا|باجر|غدا?)|بكره|بكرا|باجر|غدا?|النهارده|اليوم|يوم (?:${WEEKDAYS.join("|")}))(?= |$)`,
  "g",
);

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
const FINISH_UNTIL_RE = new RegExp(
  `(?:هخلص|حخلص|اخلص|بخلص|افضي|هفضي|ارجع|هرجع|راجع|راجعه) (?:الساعه |ساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const EXCEPT_RE = /(?:^| )(?:غير|الا) (.+)$/;

/** Neutralizes negated busy words («مش مشغولة», «مفيش عندي شغل», «مش صعب») before checking busy/verdictOf. */
function neutralizeNegatedBusy(p: string): string {
  return p
    .replace(/(?:^| )(?:مش|مو|موب|ما) (?:مشغول|مشغوله|صعب|مستحيل)(?= |$)/g, " تمام")
    .replace(
      new RegExp(`(?:^| )(?:مفيش|مافيش|ما فيش|مافي|ما في|مافيه|ما فيه|ماكو|ما|لا|مش|مو) (?:عندي|ورايا) (?:اي )?(?:ال)?${COMMITMENT}(?= |$)`, "g"),
      " تمام",
    )
    .replace(
      new RegExp(`(?:^| )(?:مفيش|مافيش|ما فيش|مافي|ما في) (?:ال)?${COMMITMENT}(?= |$)`, "g"),
      " تمام",
    )
    .replace(/\s+/g, " ")
    .trim();
}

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

const periodBounds = (word: string): { startMin: number; endMin: number } => {
  if (/^صباحا|^الصبح/.test(word)) return { startMin: 480, endMin: 720 };
  if (/الضهر|الظهر/.test(word)) return { startMin: 720, endMin: 900 };
  if (/العصر/.test(word)) return { startMin: 900, endMin: 1080 };
  return { startMin: 1080, endMin: 1440 };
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

/** Splits a reply into separate thoughts at punctuation, pivots (بس/لكن/ممكن), and second day mentions. */
function splitClauses(raw: string): string[] {
  const parts = raw
    .split(/[،,؛;.\n]+|\s+بس(?=\s+\S)|\s+و?لكن(?=\s+\S)|(?<!(?:مش|مو|ما))\s+ممكن(?=\s+\S)/)
    .map((s) => s.trim())
    .filter(Boolean);
  const out: string[] = [];
  for (const part of parts) {
    const p = plain(part);
    const hits = [...p.matchAll(DAY_TOKEN_RE)];
    if (hits.length >= 2) {
      // Split right before the second day token in the raw text.
      const secondWord = hits[1][0].trim();
      const rawIdx = part.lastIndexOf(secondWord);
      if (rawIdx > 0) {
        out.push(part.slice(0, rawIdx).trim(), part.slice(rawIdx).trim());
        continue;
      }
    }
    out.push(part);
  }
  return out.filter(Boolean);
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

/** Evaluates غير / إلا inversion clauses (range, single hour, or period). */
function invertExcept(afterRaw: string): ProtectedLifeBlock[] {
  const t = normKeepTime(afterRaw);
  const r = RANGE_RE.exec(t);
  if (r) {
    const span = resolveRange(r);
    if (!span) return [];
    const blocks: ProtectedLifeBlock[] = [];
    if (span.startMin > 0) blocks.push({ startMin: 0, endMin: span.startMin, reason: "quiet" });
    if (span.endMin < 1440) blocks.push({ startMin: span.endMin, endMin: 1440, reason: "quiet" });
    return blocks;
  }
  const afterH = new RegExp(`بعد (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`).exec(t);
  if (afterH) {
    const endMin = resolveHour(Number(afterH[1]), Number(afterH[2] ?? 0), afterH[3] ?? "");
    return endMin !== null && endMin > 0 ? [{ startMin: 0, endMin, reason: "quiet" }] : [];
  }
  const beforeH = new RegExp(`قبل (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`).exec(t);
  if (beforeH) {
    const startMin = resolveHour(Number(beforeH[1]), Number(beforeH[2] ?? 0), beforeH[3] ?? "");
    return startMin !== null && startMin < 1440 ? [{ startMin, endMin: 1440, reason: "quiet" }] : [];
  }
  const afterP = new RegExp(`بعد ${PART}(?= |$)`).exec(t);
  if (afterP) {
    const word = afterP[1];
    const endMin = /المغرب|العشا|بالليل|بليل|مساء/.test(word) ? 1080 : /العصر/.test(word) ? 900 : 720;
    return [{ startMin: 0, endMin, reason: "quiet" }];
  }
  return [];
}

/**
 * Extracts private busy blocks from a relative's `agent_ask` reply.
 * Returns `[]` when the question did not ask about availability, when the clause refers to another
 * day, when the member said yes (unless a timed commitment stands beside it), or when unclear.
 */
export function busyFromAskReply(
  status: string,
  answer: string,
  ctx?: { question?: string | null; planDay?: string; askedDay?: string },
): ProtectedLifeBlock[] {
  const raw = String(answer ?? "").trim();
  const declined = status === "declined";

  // Question gate applies to ALL refusals, not just bare «لا».
  if (ctx?.question !== undefined && !asksAvailability(ctx.question)) return [];

  const questionDay = ctx?.askedDay ? dayInText(String(ctx.question ?? ""), ctx.askedDay) : null;
  const clauses = raw ? splitClauses(raw) : [];

  const matching = clauses.filter((clause) => {
    if (!ctx?.planDay || !ctx.askedDay || !/^\d{4}-\d{2}-\d{2}$/.test(ctx.askedDay)) return true;
    const cDay = dayInText(clause, ctx.askedDay) ?? questionDay ?? ctx.askedDay;
    return cDay === ctx.planDay;
  });

  if (raw && matching.length === 0) return [];
  if (!raw) return declined ? [{ startMin: 0, endMin: 1440, reason: "rest" }] : [];

  const timedBlocks: ProtectedLifeBlock[] = [];
  let sawBusy = false;
  let sawPositive = false;

  for (const clause of matching) {
    const cleaned = neutralizeNegatedBusy(plain(clause));
    const t = normKeepTime(neutralizeNegatedBusy(clause));

    // Non-availability negation («لا مش عايزة لبن», «لا الدوا مش ناقص», «لا شكرا»).
    if (NON_AVAIL_NO.test(cleaned)) continue;

    const verdict = verdictOf(cleaned);
    const hasBusy = EXTRA_REFUSAL.test(cleaned) || AT_COMMITMENT.test(cleaned) || verdict === "no";
    const hasOverrideYes = /(?:^| )(?:لا |لاء )(?:خلاص )?(?:هعدي|هروح|هجيب|هاخد|هوصل|هحاول)(?= |$)/.test(cleaned);
    const hasPositive = (!hasBusy || hasOverrideYes) && (verdict === "yes" || POSITIVE_CUE.test(cleaned));

    if (hasOverrideYes) {
      sawPositive = true;
      continue;
    }

    // Handle «غير» / «إلا» inversion first when the clause expresses being busy/unable.
    const exceptMatch = EXCEPT_RE.exec(cleaned);
    if (exceptMatch && hasBusy) {
      timedBlocks.push(...invertExcept(exceptMatch[1]));
      sawBusy = true;
      continue;
    }

    // Handle «هخلص الساعة 4» after an earlier busy clause.
    const fin = FINISH_UNTIL_RE.exec(t);
    if (fin && (sawBusy || hasBusy)) {
      const endMin = resolveHour(Number(fin[1]), Number(fin[2] ?? 0), fin[3] ?? "");
      if (endMin !== null && endMin > 0) timedBlocks.push({ startMin: 0, endMin, reason: "quiet" });
      sawBusy = true;
      continue;
    }

    if (hasBusy) {
      sawBusy = true;
      const r = RANGE_RE.exec(t);
      if (r) {
        const span = resolveRange(r);
        if (span) timedBlocks.push({ ...span, reason: "quiet" });
        continue;
      }
      const u = UNTIL_RE.exec(t);
      if (u) {
        const endMin = resolveHour(Number(u[1]), Number(u[2] ?? 0), u[3] ?? "");
        if (endMin !== null && endMin > 0) timedBlocks.push({ startMin: 0, endMin, reason: "quiet" });
        continue;
      }
      const f = FROM_RE.exec(t);
      if (f) {
        const startMin = resolveHour(Number(f[1]), Number(f[2] ?? 0), f[3] ?? "");
        if (startMin !== null && startMin < 1440) timedBlocks.push({ startMin, endMin: 1440, reason: "quiet" });
        continue;
      }
      const s = SINGLE_RE.exec(t);
      if (s) {
        const startMin = resolveHour(Number(s[1]), Number(s[2] ?? 0), s[3] ?? "");
        if (startMin !== null && startMin < 1440) {
          timedBlocks.push({ startMin, endMin: Math.min(1440, startMin + 60), reason: "quiet" });
        }
        continue;
      }
      const per = PERIOD_RE.exec(t);
      if (per) {
        timedBlocks.push({ ...periodBounds(per[1]), reason: "quiet" });
        continue;
      }
      continue;
    }

    if (hasPositive) sawPositive = true;
  }

  if (timedBlocks.length > 0) return timedBlocks;
  if (sawPositive) return [];
  if (sawBusy || declined) return [{ startMin: 0, endMin: 1440, reason: "rest" }];
  return [];
}
