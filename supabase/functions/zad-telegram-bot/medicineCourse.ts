// medicineCourse.ts — بعد «لمين الدوا؟»: «بياخده إمتى؟» ثم «دايم» ولا «لمدة» (طلب المالك). دوا ورا دوا،
// والحالة صف telegram_pending_tools (tool = med_course). الكتابة من العقل (update_pharmacy_item) بس.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { InlineKeyboardButton } from "./telegram.ts";

export const COURSE_TOOL = "med_course";

const latin = (s: string) =>
  s.replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d))).replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه");

/** «٨ الصبح و٨ بالليل» / «08:00,20:00» ⇒ "08:00,20:00". أي جزء فيه أرقام مش مفهومة ⇒ null (مابنخمّنش). */
export function parseDoseTimesReply(text: string): string | null {
  const t = latin(text.trim());
  const re = /(\d{1,2})(?::(\d{2}))?\s*(الصبح|صباحا?|ص(?![ء-ي])|الفجر|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل|ليلا|مساءا?|م(?![ء-ي])|am|pm)?/gi;
  const times: string[] = [];
  const rest = t.replace(re, (_m, hh, mm, period?: string) => {
    let h = Number(hh);
    const min = Number(mm ?? 0);
    const am = /^(الصبح|صباح|ص$|الفجر|am)/i.test(period ?? "");
    if (period && !am && h < 12 && !(h < 5 && /ليل/.test(period))) h += 12;
    else if (h === 12 && (am || /ليل/.test(period ?? ""))) h = 0;
    times.push(h > 23 || min > 59 ? "bad" : `${String(h).padStart(2, "0")}:${String(min).padStart(2, "0")}`);
    return " ";
  });
  // الباقي حروف ربط بس: غير كده دي رسالة تانية، مش مواعيد.
  const filler = /(^|\s)(و|الساعه|ساعه|مره|في|اليوم|كل|يوم|بياخده|بياخدها)(?=\s|$)/g;
  if (times.length === 0 || times.includes("bad") || rest.replace(/[،,.\-]/g, " ").replace(filler, " ").replace(filler, " ").trim()) {
    return null;
  }
  return [...new Set(times)].sort().join(",");
}

/** «أسبوع» / «١٠ أيام» / «شهرين» / «14» ⇒ عدد الأيام (١..٣٦٥٠)، وإلا null. */
export function parseCourseDays(text: string): number | null {
  const m = latin(text.trim()).match(/^(?:لمده\s*)?(\d{1,4})?\s*(يوم|ايام|يومين|اسبوع|اسابيع|اسبوعين|شهر|شهور|اشهر|شهرين|سنه)?$/);
  if (!m || (!m[1] && !m[2])) return null;
  const unit = m[2] ?? "يوم";
  const size = unit.startsWith("اسب") || unit === "اسابيع" ? 7 : /شهر|اشهر|شهور/.test(unit) ? 30 : unit === "سنه" ? 365 : 1;
  const count = m[1] ? Number(m[1]) : unit.endsWith("ين") ? 2 : 1;
  const days = count * size;
  return days >= 1 && days <= 3650 ? days : null;
}

export function courseKindKeyboard(pendingId: string): InlineKeyboardButton[][] {
  return [[{ text: "دايم", callback_data: `mc:${pendingId}:p` }, { text: "لمدة", callback_data: `mc:${pendingId}:t` }]];
}

export function parseCourseCallback(data: string): { pendingId: string; kind: "permanent" | "period" } | null {
  const m = data.match(/^mc:([0-9a-fA-F-]{36}):(p|t)$/);
  return m ? { pendingId: m[1], kind: m[2] === "p" ? "permanent" : "period" } : null;
}

interface CourseState {
  names: string[];
  target: Record<string, unknown>;
  step: "times" | "kind" | "days";
  times?: string;
  prompt_message_id?: number;
}
type Row = { id: string; input: CourseState; status: string; expires_at: string };

export interface CourseDeps {
  sb: SupabaseClient;
  userId: string;
  chatId: number;
  exec: (tool: string, input: Record<string, unknown>) => Promise<{ ok: boolean; summary?: string }>;
  /** بيبعت وبيرجّع رقم الرسالة. من غير keyboard = force_reply. */
  ask: (text: string, keyboard?: InlineKeyboardButton[][]) => Promise<number | undefined>;
  say: (text: string) => Promise<unknown>;
}

async function askStep(deps: CourseDeps, id: string, state: CourseState): Promise<void> {
  const name = `«${state.names[0]}»`;
  const messageId = state.step === "times"
    ? await deps.ask(`${name} بياخده إمتى؟ (مثلاً «٨ الصبح و٨ بالليل»)`)
    : state.step === "kind"
    ? await deps.ask(`${name} دايم ولا لمدة معينة؟`, courseKindKeyboard(id))
    : await deps.ask(`${name} لمدة قد إيه؟ (مثلاً «أسبوع» أو «١٠ أيام»)`);
  await deps.sb.from("telegram_pending_tools").update({ input: { ...state, prompt_message_id: messageId } }).eq("id", id);
}

/** `times` = مواعيد اتقالت مع الدوا نفسه (دوا واحد) ⇒ نبدأ من «دايم ولا لمدة». */
export async function startCourse(deps: CourseDeps, names: string[], target: Record<string, unknown>, times?: string): Promise<void> {
  if (names.length === 0) return;
  await deps.sb.from("telegram_pending_tools").update({ status: "cancelled" })
    .eq("user_id", deps.userId).eq("tool", COURSE_TOOL).eq("status", "pending");
  const state: CourseState = { names, target, step: times ? "kind" : "times", ...(times ? { times } : {}) };
  const { data, error } = await deps.sb.from("telegram_pending_tools")
    .insert({ user_id: deps.userId, chat_id: deps.chatId, tool: COURSE_TOOL, input: state, summary: names[0] })
    .select("id").single();
  if (error || !data) {
    console.warn("[medicine_course] pending insert failed:", error?.message);
    return;
  }
  await askStep(deps, (data as { id: string }).id, state);
}

async function finish(deps: CourseDeps, row: Row, days: number | null): Promise<void> {
  const { names, target, times } = row.input;
  const res = await deps.exec("update_pharmacy_item", {
    name: names[0],
    ...target,
    ...(times ? { dose_times: times, times_explicit: true } : {}),
    is_recurring: days === null,
    ...(days === null ? {} : { course_days: days }),
  });
  if (!res.ok) {
    console.warn("[medicine_course] update refused:", (res.summary ?? "no summary").slice(0, 300));
    await deps.say("معلش، ماقدرتش أحفظ المدة والمواعيد — جرب تاني.");
    return;
  }
  await deps.say(`تمام، «${names[0]}» ${days === null ? "دايم" : `لمدة ${days} يوم، وبعدها يتشال من الصيدلية ويفضل في التاريخ المرضي`}.`);
  const rest = names.slice(1);
  if (rest.length === 0) {
    await deps.sb.from("telegram_pending_tools").update({ status: "confirmed" }).eq("id", row.id);
    return;
  }
  await askStep(deps, row.id, { names: rest, target, step: "times" });
}

/** رد كتابة. false = مش رد على سؤال الدوا، الرسالة تكمّل للعقل. */
export async function courseText(deps: CourseDeps, text: string, replyToId?: number): Promise<boolean> {
  const { data } = await deps.sb.from("telegram_pending_tools").select("id,input,status,expires_at")
    .eq("user_id", deps.userId).eq("tool", COURSE_TOOL).eq("status", "pending")
    .order("created_at", { ascending: false }).limit(1);
  const row = (data as Row[] | null)?.[0];
  if (!row || new Date(row.expires_at).getTime() < Date.now() || row.input.step === "kind") return false;
  const isReply = replyToId !== undefined && replyToId === row.input.prompt_message_id;
  if (row.input.step === "times") {
    const times = parseDoseTimesReply(text);
    if (times) await askStep(deps, row.id, { ...row.input, step: "kind", times });
    else if (isReply) await askStep(deps, row.id, row.input);
    return times !== null || isReply;
  }
  const days = parseCourseDays(text);
  if (days !== null) await finish(deps, row, days);
  else if (isReply) await askStep(deps, row.id, row.input);
  return days !== null || isReply;
}

/** زرار «دايم» / «لمدة». */
export async function courseButton(deps: CourseDeps, press: { pendingId: string; kind: "permanent" | "period" }): Promise<void> {
  const { data } = await deps.sb.from("telegram_pending_tools").select("id,input,status,expires_at")
    .eq("id", press.pendingId).eq("user_id", deps.userId).eq("tool", COURSE_TOOL).maybeSingle();
  const row = data as Row | null;
  if (!row || row.status !== "pending" || row.input.step !== "kind" || new Date(row.expires_at).getTime() < Date.now()) {
    await deps.say("السؤال ده اتقفل.");
    return;
  }
  if (press.kind === "period") await askStep(deps, row.id, { ...row.input, step: "days" });
  else await finish(deps, row, null);
}
