// Pure parser turning an answered agent_ask reply from a family member into private busy blocks
// for the family day plan (Decision Engine Row 1B). Raw reply text is never returned or exposed.
// Rule of safety: an hour or range counts only beside a word that says busy, and when the direction
// or question intent is unclear we return [] — a wrong block is worse than none.
import type { ProtectedLifeBlock } from "../_shared/familyAgentMesh.ts";
import { fold, normalizeDigits } from "./fastPath.ts";
import { plain, verdictOf } from "./familyQuestion.ts";

const DAY_MS = 86_400_000;
const PART = "(الصبح|صباحا|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|مساء)";
const COMMITMENT =
  "(?:شغل|دوام|ميعاد|معاد|موعد|اجتماع|امتحان|محاضره|دكتور|كشف|عياده|مقابله|كورس|تمرين|مشوار|التزام|سفر|زياره)";

const NEG_BEFORE = "(?:مش|ما|مو|مب|موب|مفيش|مافيش|مافيه|مافي|ماكو|لا|بدون|بلا)";
const NEG_WORD = new RegExp(`^${NEG_BEFORE}$`);

/** Commitment phrase not preceded by a negation word («مفيش عندي شغل», «ما عندي دوام»). */
const HAS_COMMITMENT = new RegExp(
  `(?:^| )(?<!(?:^| )${NEG_BEFORE} (?:في )?)(?:عندي|ورايا|وراه|وراها|عنده|عندها) (?:ال)?${COMMITMENT}(?= |$)`,
);

/** Narrow gaps where verdictOf does not yet recognize a refusal. */
const EXTRA_NO = /(?:^| )(?:ما ينفعش?|ماينفع|مبقدر|(?:مش|مو|موب|مب) متاحه?|موب (?:فاضيه?|موجوده?))(?= |$)/;

/** Action promises or tentative replies that soften an untimed refusal/commitment. */
const WILL_DO = /(?:^| )(?:هعدي|حعدي|اعدي|هروح|حروح|هجيب|حجيب|هجيبه|هجيبها|هاخد|حاخد|هوصل|حوصل|هوصلها|هوصله)(?= |$)/;
const MAYBE = /(?:^| )(?:[هحب]?ا?حاول|يمكن|احتمال|غالبا|[هح]شوف|اشوف)(?= |$)/;

const BARE_REFUSAL =
  /^(?:لا|لاء|no|اسف|اسفه|للاسف)(?: (?:والله|معلش|معليش|النهارده|اليوم|بكره|بكرا|باجر|غدا))?$/;

const ASKS_AVAIL =
  /(?:^| )(?:فاضي|فاضيه|متفرغ|متفرغه|موجود|موجوده|متاح|متاحه|تقدر|تقدري|يقدر|تقدروا|ينفع|تنفع|ممكن|تروح|تروحي|تيجي|تجي|تعدي|تجيب|تجيبي|تاخد|تاخدي|توصل|توصلي|تستن[ييا]?|تكون|تكوني)(?= |$)/;

const WEEKDAYS = ["الاحد|الحد", "الاتنين|الاثنين", "التلات|الثلاثاء", "الاربع|الاربعاء", "الخميس", "الجمعه", "السبت"];
const DAY_WORD = new RegExp(`^(?:النهارده|اليوم|بكره|بكرا|باجر|غدا?|${WEEKDAYS.join("|")})$`);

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
const PART_POINT: Record<string, number> = {
  "الصبح": 480, "صباحا": 480,
  "الضهر": 720, "الظهر": 720,
  "العصر": 960,
  "المغرب": 1080, "مساء": 1080,
  "العشا": 1200, "بالليل": 1200, "بليل": 1200,
};
const PART_RANGE_RE = new RegExp(`من ${PART} (?:لحد|لغايه|الي|حتي|لين|ل) ${PART}(?= |$)`);
const UNTIL_RE = new RegExp(
  `(?:(?:قبل|لحد|لغايه|الي|حتي|لين) (?:الساعه )?|للساعه )(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const UNTIL_PART_RE = new RegExp(`(?:قبل|لحد|لغايه|الي|حتي|لين) ${PART}(?= |$)`);
const FROM_RE = new RegExp(
  `(?:بعد|من) (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const FROM_PART_RE = new RegExp(`(?:بعد|من) ${PART}(?= |$)`);
const SINGLE_RE = new RegExp(
  `(?<!(?:قبل|لحد|لغايه|الي|حتي|لين|بعد|من|للساعه) )(?:الساعه|ساعه) (\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
const PERIOD_RE = new RegExp(`(?:^| )${PART}(?: بس)?(?= |$)`);
const FINISH_AT_RE = new RegExp(
  `(?:^| )(?:[هحب]?[ان]?خلص|[هحب]?[ان]?فضي|[هحب]?[ان]?رجع)(?: (?:ال)?(?:شغل|دوام))? (?:(?:الساعه|ساعه|علي الساعه|علي|بعد الساعه|بعد) )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$)`,
);
/** Exception clause («غير ...» / «إلا ...»), excluding clock phrases like «4 إلا ربع». */
const EXCEPT_RE = /(?:^| )(?<!\d )(?:غير|الا)(?! (?:ربع|تلت|ثلث)(?: |$)) (.+)$/;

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

const extractWindow = (t: string): { startMin: number; endMin: number } | null => {
  const r = RANGE_RE.exec(t);
  if (r) return resolveRange(r);
  const pr = PART_RANGE_RE.exec(t);
  if (pr) {
    const startMin = PART_POINT[pr[1]], endMin = PART_POINT[pr[2]];
    return startMin !== undefined && endMin !== undefined && endMin > startMin ? { startMin, endMin } : null;
  }
  const u = UNTIL_RE.exec(t);
  if (u) {
    const endMin = resolveHour(Number(u[1]), Number(u[2] ?? 0), u[3] ?? "");
    return endMin !== null && endMin > 0 ? { startMin: 0, endMin } : null;
  }
  const up = UNTIL_PART_RE.exec(t);
  if (up) {
    const endMin = PART_POINT[up[1]];
    return endMin !== undefined && endMin > 0 ? { startMin: 0, endMin } : null;
  }
  const f = FROM_RE.exec(t);
  if (f) {
    const startMin = resolveHour(Number(f[1]), Number(f[2] ?? 0), f[3] ?? "");
    return startMin !== null && startMin < 1440 ? { startMin, endMin: 1440 } : null;
  }
  const fp = FROM_PART_RE.exec(t);
  if (fp) {
    const startMin = PART_POINT[fp[1]];
    return startMin !== undefined && startMin < 1440 ? { startMin, endMin: 1440 } : null;
  }
  const s = SINGLE_RE.exec(t);
  if (s) {
    const startMin = resolveHour(Number(s[1]), Number(s[2] ?? 0), s[3] ?? "");
    return startMin !== null && startMin < 1440 ? { startMin, endMin: Math.min(1440, startMin + 60) } : null;
  }
  const per = PERIOD_RE.exec(t);
  if (per) {
    const word = per[1];
    if (/^صباحا|^الصبح/.test(word)) return { startMin: 480, endMin: 720 };
    if (/الضهر|الظهر/.test(word)) return { startMin: 720, endMin: 900 };
    if (/العصر/.test(word)) return { startMin: 900, endMin: 1080 };
    return { startMin: 1080, endMin: 1440 };
  }
  return null;
};

const invertWindow = (span: { startMin: number; endMin: number }): ProtectedLifeBlock[] => {
  const blocks: ProtectedLifeBlock[] = [];
  if (span.startMin > 0) blocks.push({ startMin: 0, endMin: span.startMin, reason: "quiet" });
  if (span.endMin < 1440) blocks.push({ startMin: span.endMin, endMin: 1440, reason: "quiet" });
  return blocks;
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

type ThoughtKind = "no" | "bare_no" | "commitment" | "yes" | "maybe" | null;

function thoughtKind(th: string, allowNo: boolean): ThoughtKind {
  const p = plain(th);
  if (!p) return null;
  if (BARE_REFUSAL.test(p)) return allowNo ? "bare_no" : null;
  let v = verdictOf(th);
  // A leading «لا» only refuses the whole reply when bare; beside a topic clause («لا مش عايزة لبن») let the rest decide.
  if (v === "no" && /^(?:لا|لاء|no) /.test(p)) v = verdictOf(p.replace(/^(?:لا|لاء|no) /, ""));
  if (EXTRA_NO.test(p) || v === "no") return allowNo ? "no" : null;
  if (HAS_COMMITMENT.test(p)) return "commitment";
  if (v === "yes" || WILL_DO.test(p)) return "yes";
  if (MAYBE.test(p)) return "maybe";
  return null;
}

function splitThoughts(raw: string): string[] {
  const out: string[] = [];
  for (const seg of raw.split(/[،,.؛!؟?\n]+/)) {
    const ws = seg.trim().split(/\s+/).filter(Boolean);
    let cur: string[] = [];
    for (let i = 0; i < ws.length; i++) {
      const w = plain(ws[i]);
      const prev = i > 0 ? plain(ws[i - 1]) : "";
      const next = i + 1 < ws.length ? plain(ws[i + 1]) : "";
      const curText = cur.join(" ");
      const isTurn = (w === "بس" && i + 1 < ws.length) || w === "لكن" || w === "ولكن";
      const isMaybe = w === "ممكن" && !NEG_WORD.test(prev);
      const startsDay =
        (w === "بعد" && /^(?:بكره|بكرا|باجر|غدا?)$/.test(next)) ||
        (w === "يوم" && DAY_WORD.test(next)) ||
        (DAY_WORD.test(w) && !/^(?:بعد|يوم|طول|غير|الا)$/.test(prev));
      const newDayAfterVerdict = startsDay && thoughtKind(curText, true) !== null &&
        (dayInText(curText, "2000-01-02") !== null || thoughtKind(ws.slice(i).join(" "), true) !== null);
      if (cur.length > 0 && (isTurn || isMaybe || newDayAfterVerdict)) {
        out.push(curText);
        cur = [];
      }
      cur.push(ws[i]);
    }
    if (cur.length > 0) out.push(cur.join(" "));
  }
  return out.filter((s) => plain(s).length > 0);
}

/** True when the question asked whether the member is free or able to do something. */
export function asksAvailability(question: string | null | undefined): boolean {
  const p = plain(String(question ?? ""));
  return !!p && ASKS_AVAIL.test(p);
}

/** Picks the day a reply refers to: first busy/refusal thought, else reply text, else question text, else askedDay. */
export function replyTargetDay(
  answer: string,
  question: string | null | undefined,
  askedDay: string | undefined,
): string | null {
  if (!askedDay || !/^\d{4}-\d{2}-\d{2}$/.test(askedDay)) return null;
  for (const th of splitThoughts(String(answer ?? ""))) {
    const k = thoughtKind(th, true);
    if (k === "no" || k === "bare_no" || k === "commitment") {
      const d = dayInText(th, askedDay);
      if (d) return d;
    }
  }
  return dayInText(answer, askedDay) ?? dayInText(String(question ?? ""), askedDay) ?? askedDay;
}

/**
 * Extracts private busy blocks from a relative's `agent_ask` reply.
 * Splits the reply into thoughts, reads yes/no via `verdictOf`, inverts `غير`/`إلا` windows,
 * and returns `[]` when the reply refers to another day, accepts/softens without a timed commitment,
 * or answers a non-availability question.
 */
export function busyFromAskReply(
  status: string,
  answer: string,
  ctx?: { question?: string | null; planDay?: string; askedDay?: string },
): ProtectedLifeBlock[] {
  const raw = String(answer ?? "").trim();
  const declined = status === "declined";
  const questionAllowsNo = ctx?.question !== undefined ? asksAvailability(ctx.question) : true;
  const bareAllowsNo = ctx?.question !== undefined ? asksAvailability(ctx.question) : declined;
  const baseDay = ctx?.askedDay && /^\d{4}-\d{2}-\d{2}$/.test(ctx.askedDay) ? ctx.askedDay : null;
  const refDay = baseDay ?? "2000-01-02";
  const defaultDay = (ctx?.question ? dayInText(ctx.question, refDay) : null) ?? refDay;

  type Analyzed = {
    day: string;
    kind: ThoughtKind;
    blocks: ProtectedLifeBlock[];
    hasExcept: boolean;
    finishMin: number | null;
  };
  const analyzed: Analyzed[] = [];
  let curDay = defaultDay;
  for (const th of splitThoughts(raw)) {
    const explicitDay = dayInText(th, refDay);
    if (explicitDay) curDay = explicitDay;
    const t = normKeepTime(th);
    const kind = thoughtKind(th, questionAllowsNo);
    let blocks: ProtectedLifeBlock[] = [];
    let hasExcept = false;
    let finishMin: number | null = null;
    if (kind === "no" || kind === "commitment") {
      const exceptMatch = kind === "no" ? EXCEPT_RE.exec(t) : null;
      if (exceptMatch) {
        hasExcept = true;
        const span = extractWindow(exceptMatch[1]);
        if (span) blocks = invertWindow(span);
      } else {
        const span = extractWindow(t);
        if (span) blocks = [{ ...span, reason: "quiet" }];
      }
    } else if (kind === null || kind === "yes") {
      const fm = FINISH_AT_RE.exec(t);
      if (fm) finishMin = resolveHour(Number(fm[1]), Number(fm[2] ?? 0), fm[3] ?? "");
    }
    analyzed.push({ day: curDay, kind, blocks, hasExcept, finishMin });
  }

  let active: Analyzed[];
  if (ctx?.planDay && baseDay) {
    active = analyzed.filter((a) => a.day === ctx.planDay);
    if (active.length === 0 && analyzed.length > 0) return [];
  } else {
    const firstBusy = analyzed.find((a) => a.kind === "no" || a.kind === "commitment" || a.kind === "bare_no");
    active = firstBusy ? analyzed.filter((a) => a.day === firstBusy.day) : analyzed;
  }

  const timedBlocks = active.flatMap((a) => (a.kind === "no" || a.kind === "commitment") ? a.blocks : []);
  if (timedBlocks.length > 0) return timedBlocks;

  const hasTimelessBusy = active.some((a) => (a.kind === "no" && !a.hasExcept) || a.kind === "commitment");
  const finishMin = active.find((a) => a.finishMin !== null && a.finishMin > 0)?.finishMin ?? null;
  if (hasTimelessBusy && finishMin !== null) return [{ startMin: 0, endMin: finishMin, reason: "quiet" }];

  if (active.some((a) => a.kind === "yes" || a.kind === "maybe")) return [];

  if (hasTimelessBusy || (bareAllowsNo && active.some((a) => a.kind === "bare_no"))) {
    return [{ startMin: 0, endMin: 1440, reason: "rest" }];
  }

  if (declined && bareAllowsNo && (!ctx?.planDay || !baseDay || defaultDay === ctx.planDay)) {
    return [{ startMin: 0, endMin: 1440, reason: "rest" }];
  }

  return [];
}
