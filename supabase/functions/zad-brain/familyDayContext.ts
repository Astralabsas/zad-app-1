// Pure parser turning an answered agent_ask reply from a family member into private busy blocks
// for the family day plan (Decision Engine Row 1B). Raw reply text is never returned or exposed.
import type { ProtectedLifeBlock } from "../_shared/familyAgentMesh.ts";
import { fold, normalizeDigits } from "./fastPath.ts";
import { plain, verdictOf } from "./familyQuestion.ts";

const PART = "(الصبح|صباحا|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|مساء)";
const BUSY_WORDS =
  /(?:^| )(?:مش فاضي|مش فاضيه|مو فاضي|مو فاضيه|مشغول|مشغوله|عندي|ورايا|مقدرش|ماقدرش|مااقدرش|مش هقدر|مبقدر|صعب|مستحيل|ماينفعش|مينفعش|ميعاد|معاد|موعد|شغل|دوام|امتحان|محاضره|دكتور|اجتماع|مقابله|كورس|تمرين|عياده)(?= |$)/;
const FULL_DAY_NO =
  /(?:^| )(?:مش فاضي|مش فاضيه|مو فاضي|مو فاضيه|مشغول|مشغوله|مقدرش|ماقدرش|مااقدرش|مش هقدر|مبقدر|صعب|مستحيل|ماينفعش|مينفعش|(?:لا|لاء)(?! (?:شكرا|تسلم|يعطيك|مشكور|عادي|كله تمام)))(?= |$)/;

const RANGE_RE = new RegExp(
  `من (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})? ?(?:لحد|لغايه|الي|حتي|ل) ?(?:الساعه )?(\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$|[.،,!])`,
);
const SINGLE_RE = new RegExp(
  `(?:الساعه|ساعه) (\\d{1,2})(?::(\\d{2}))?(?: ${PART})?(?= |$|[.،,!])`,
);

/** Keeps colons for HH:MM and drops tatweel without splitting «لـ2». */
const normKeepTime = (s: string): string =>
  fold(normalizeDigits(s))
    .replace(/\u0640/g, "")
    .replace(/[^\p{L}\p{N}:\s.،,!]/gu, " ")
    .replace(/ء(?=\s|$)/g, "")
    .replace(/\s+/g, " ")
    .trim();

const hour24 = (h: number, part: string): number =>
  /^صباحا|^الصبح/.test(part)
    ? h % 12
    : /الضهر|الظهر/.test(part)
    ? (h >= 10 ? h : h + 12)
    : (h % 12) + (h % 12 < 5 && /ليل/.test(part) ? 24 : 12);

const daytimeHour = (h: number): number => h >= 7 && h <= 12 ? h : h >= 1 && h <= 6 ? h + 12 : h;

/**
 * Extracts private busy blocks from a relative's `agent_ask` reply.
 * Returns `{ reason: "quiet" }` for explicit hour ranges / single hours (60 min),
 * `{ startMin: 0, endMin: 1440, reason: "rest" }` for a declined / full-day refusal,
 * or `[]` when the reply says they are free or gives no busy signal.
 */
export function busyFromAskReply(status: string, answer: string): ProtectedLifeBlock[] {
  const raw = String(answer ?? "").trim();
  const p = plain(raw);
  const t = normKeepTime(raw);
  const declined = status === "declined";
  const verdict = raw ? verdictOf(raw) : null;
  const saysBusy = declined || verdict === "no" || BUSY_WORDS.test(p);

  if (saysBusy && t) {
    const r = RANGE_RE.exec(t);
    if (r) {
      const h1 = Number(r[1]), m1 = Number(r[2] ?? 0), p1 = r[3] ?? "";
      const h2 = Number(r[4]), m2 = Number(r[5] ?? 0), p2 = r[6] ?? "";
      if (h1 <= 24 && h2 <= 24 && m1 < 60 && m2 < 60) {
        const endH = p2 ? hour24(h2, p2) : h2 > 12 ? h2 : h2 === 12 ? 12 : daytimeHour(h2);
        const startH = p1
          ? hour24(h1, p1)
          : h1 > 12
          ? h1
          : p2 && h1 % 12 + 12 < endH
          ? h1 % 12 + 12
          : p2 || h1 % 12 >= 7
          ? h1 % 12 || 12
          : h1 % 12 + 12;
        const startMin = startH * 60 + m1;
        let endMin = endH * 60 + m2;
        if (!p2 && endMin <= startMin && h2 <= 12) endMin += 12 * 60;
        if (startMin >= 0 && startMin < 1440 && endMin > startMin) {
          return [{ startMin, endMin: Math.min(1440, endMin), reason: "quiet" }];
        }
      }
    }

    const s = SINGLE_RE.exec(t);
    if (s) {
      const h = Number(s[1]), m = Number(s[2] ?? 0), part = s[3] ?? "";
      if (h <= 24 && m < 60) {
        const startH = part ? hour24(h, part) : h > 12 ? h : daytimeHour(h);
        const startMin = startH * 60 + m;
        if (startMin >= 0 && startMin < 1440) {
          return [{ startMin, endMin: Math.min(1440, startMin + 60), reason: "quiet" }];
        }
      }
    }
  }

  if (declined || (verdict === "no" && FULL_DAY_NO.test(p))) {
    return [{ startMin: 0, endMin: 1440, reason: "rest" }];
  }
  return [];
}
