// A clear appointment in the customer's own words is kept by the system when the model fails or only talks
// (production, 26 Dec 2026: «عندي امتحان يوم الاتنين من ١٠ لـ١٢», model_unavailable, nothing stored).

import { AR_DAYS, dayIndex } from "./noGuess.ts";
import { type LocalNow, plain, saidWeekdays, statedStart } from "./saidTime.ts";
import type { BookingConflict } from "./scheduleGuard.ts";

const bounded = (words: string) => new RegExp(`(^| )(?:${words})( |$)`);

/** A question, a condition or doubt, a negation, the past, a change, or a relative's appointment. */
const NOT_STATED = [
  "[وف]?(?:ايه|امتي|كام|هل|فين|ازاي|ليه|مين|ولا|او)",
  "[وف]?(?:لو|لما|اذا|يمكن|ممكن|احتمال|غالبا|شكلي|شكله)",
  "[وف]?(?:مش|مو|مفيش|معنديش|ماعنديش|ماورايش|مورايش|مبقاش|معدش)",
  // «فكرني قبلها»: the lead time is the model's to read.
  "[وف]?(?:قبلها|قبله)",
  "[وف]?(?:كان|كانت|فات|فاتت|خلصت|خلص|رحت|روحت)",
  "[وف]?(?:الغي|الغيت|الغيه|اتلغي|ملغي|اتاجل|تاجل|اجل|اجلت|غير|بدل|امسح|احذف|شيل|كنسل|اتغير)",
  "[وفلب]*(?:ابني|ابنتي|بنتي|ولدي|طفلي|مراتي|زوجتي|جوزي|زوجي|امي|ماما|ابويا|بابا|والدي|والدتي|اخويا|اخي|اختي|جدي|جدتي|" +
  "عيالي|ولادي|العيال|الولاد|حماتي|حمايا|خالتي|خالي|عمتي|عمي|صاحبي|صاحبتي|خطيبي|خطيبتي)",
].map(bounded);

const TRIGGER = /^[وف]?(عندي|ورايا|معادي|ميعادي|موعدي)$/;
const THING = /^(ال)?(امتحان|اختبار|مقابله|انترفيو|ميعاد|معاد|موعد|اجتماع|ميتنج|مشوار|دكتور|دكتوره|كشف|جلسه|محاضره|سكشن|تدريب|كورس|درس|شغل|شيفت|ورديه|حفله|فرح|خطوبه|عزومه|سفر|رحله|طياره|تحليل|اشعه|عمليه|متابعه|ندوه|ورشه|محكمه|بنك|حلاق|تمرين|ماتش|مباراه)$/;
/** Day and time words: skipped between «عندي» and the thing, and the end of the title. */
const WHEN = /^([وف]?([بل]?يوم|بكره|بكرا|باجر|باكر|غدا|بعد|الساعه|ساعه|من|الصبح|الضهر|الظهر|العصر|المغرب|العشا|بالليل|الجاي|الجايه|(ال)?(سبت|حد|احد|اتنين|اثنين|تلات|تلاتا|ثلاثاء|اربع|اربعاء|خميس|جمعه))|ل?ـ?\d.*)$/;

export function statedAppointment(words: string, now: LocalNow): { title: string; starts_at: string } | null {
  const text = plain(words);
  if (words.length > 160 || /[?؟]/.test(words) || NOT_STATED.some((re) => re.test(text))) return null;
  const tokens = words.trim().split(/\s+/)
    .map((raw) => ({ word: raw.replace(/[^\p{L}\p{M}\p{N}]+/gu, ""), ends: /[.،,؛!\n]$/.test(raw), norm: plain(raw) }))
    .filter((t) => t.norm);
  let at = tokens.findIndex((t) => TRIGGER.test(t.norm));
  if (at < 0) return null;
  // «معادي مع الدكتور»: the thing comes after «مع» or «عند».
  do at++; while (at < tokens.length && (WHEN.test(tokens[at].norm) || /^(مع|عند)$/.test(tokens[at].norm)));
  if (!THING.test(tokens[at]?.norm ?? "")) return null;
  const title: string[] = [];
  for (const t of tokens.slice(at, at + 4)) {
    if (title.length && (WHEN.test(t.norm) || /^(في|ان|عشان|علشان|بس|و.*)$/.test(t.norm))) break;
    title.push(t.word);
    if (t.ends) break;
  }
  const starts_at = statedStart(words, now);
  return starts_at ? { title: title.join(" "), starts_at } : null;
}

/**
 * Writes the stated appointment through [write] (runTool add_appointment) and returns the sentence to say,
 * or null when nothing clear was said or the model already dealt with an appointment this turn.
 */
export async function keepStated(o: {
  words: string;
  now: (LocalNow & { time_zone?: string }) | undefined;
  /** Tools that already ran or wait on a card. */
  done: readonly string[];
  write: (tool: string, input: Record<string, unknown>) => Promise<{ wrote: boolean }>;
  conflicts: (input: { title: string; starts_at: string }) => Promise<BookingConflict[] | null>;
}): Promise<string | null> {
  if (!o.now?.date || !o.now.time || o.done.some((t) => /^(add|update|delete)_appointment$|^bundle$/.test(t))) return null;
  const stated = statedAppointment(o.words, o.now);
  if (!stated) return null;
  const when = new Date(stated.starts_at);
  const zone = { timeZone: o.now.time_zone ?? "UTC" };
  if ((await o.write("add_appointment", stated)).wrote) {
    const day = when.toLocaleDateString("ar-EG", { ...zone, weekday: "long" });
    const clock = when.toLocaleTimeString("ar-EG", { ...zone, hour: "numeric", minute: "2-digit" });
    return `تمام، سجّلت «${stated.title}» يوم ${day} الساعة ${clock}، وهفكّرك في وقته.`;
  }
  const clash = await o.conflicts(stated).catch(() => null);
  return clash?.length ? `لسه ماسجّلتش «${stated.title}»: ${clash.map((c) => c.say).join("؛ ")}. أسيبه كده ولا وقت تاني؟` : null;
}

const REPLY_DAY = /(يوم\s+)?(?<![ء-ي])([وف]?[بل]?)(ال(?:أحد|احد|حد|إثنين|اثنين|إتنين|اتنين|ثلاثاء|تلاتاء|تلات|أربعاء|اربعاء|أربع|اربع|خميس|جمعة|جمعه|سبت))(?![ء-ي])/g;

/** After a write whose day was corrected, a weekday neither stored nor said by the customer becomes the stored one. */
export function fixSaidWeekday(
  reply: string,
  words: string,
  mutations: ReadonlyArray<{ tool: string; new: unknown }>,
  timeZone: string,
): string {
  const weekday = (iso: string) =>
    ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(new Date(iso).toLocaleDateString("en-US", { timeZone, weekday: "short" }));
  const written = mutations.filter((m) => /^(add|update)_appointment$/.test(m.tool))
    .map((m) => m.new as { starts_at?: string; model_starts_at?: string })
    .filter((n) => n?.starts_at);
  const fixed = written.find((n) => n.model_starts_at && weekday(n.model_starts_at) !== weekday(n.starts_at!));
  if (!fixed) return reply;
  const allowed = new Set([...written.map((n) => weekday(n.starts_at!)), ...saidWeekdays(words)]);
  return reply.replace(REPLY_DAY, (all, yom: string | undefined, prefix: string, name: string) => {
    // «الحد» is also «the limit» and «الاتنين» «both»: days only after «يوم».
    if (!yom && /^ال(حد|اتنين|إتنين)$/.test(name)) return all;
    return allowed.has(dayIndex(name)) ? all : (yom ?? "") + prefix + AR_DAYS[weekday(fixed.starts_at!)];
  });
}
