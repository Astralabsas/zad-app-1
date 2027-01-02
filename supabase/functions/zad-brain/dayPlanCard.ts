// The family day plan as a card on the brain page: the clashes are told free; the options and the «موافق» button only when the package is not used up.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { execFamilyDay } from "./familyDayTool.ts";
import type { Act } from "./familyDayMine.ts";
import { freshContext } from "./validators.ts";

export interface DayPlanCard {
  ok: boolean; day?: string; conflicts?: string[]; locked?: boolean;
  plan?: null | { plan_key: string; options: Array<{ label: string; cost_text: string; time_span: string; risk: string; recommended: boolean }>; reason: string; applied: boolean };
  error?: string;
}

/** Read-only (no attempt consumed): locked = a free account with no chat attempt left. */
/** A bad zone name throws RangeError in toLocaleDateString; Cairo is the family default. */
const zone = (tz: string): string => { try { new Intl.DateTimeFormat("en", { timeZone: tz }); return tz; } catch { return "Africa/Cairo"; } };

export async function dayLocked(sb: SupabaseClient, userId: string, tz = "UTC"): Promise<boolean> {
  const { data, error } = await sb.rpc("zad_entitlement_status", { p_user: userId, p_tz: zone(tz) });
  const s = data as { tier?: string; chat_left?: number } | null;
  // shortcut: a failed read counts as open (like the gate, which fails open); upgrade if the card starts costing a model call.
  if (error || !s || typeof s.chat_left !== "number") return false;
  return s.tier === "free" && s.chat_left < 1;
}

type Peek = Parameters<NonNullable<Parameters<typeof execFamilyDay>[6]>>[0];
// The plan key covers the caller's own steps, so the read must see them too; this act runs nothing (plan never calls it).
const noAct: Act = () => Promise.resolve("");
async function read(sb: SupabaseClient, userId: string, day: string): Promise<{ got: Peek | undefined }> {
  const box: Peek[] = [];
  await execFamilyDay(sb, userId, { action: "plan", day }, undefined, undefined, noAct, (d) => box.push(d));
  return { got: box[0] };
}

export async function dayPlanCard(sb: SupabaseClient, userId: string, dayIn: unknown, tz = "UTC"): Promise<DayPlanCard> {
  const day = typeof dayIn === "string" && /^\d{4}-\d{2}-\d{2}$/.test(dayIn) ? dayIn : new Date().toLocaleDateString("en-CA", { timeZone: zone(tz) });
  const { got } = await read(sb, userId, day);
  if (!got) return { ok: false, error: "no_plan" };
  const locked = await dayLocked(sb, userId, tz);
  const conflicts = got.collisions;
  if (locked) return { ok: true, day, conflicts, locked, plan: null };
  const options = got.options.map((o) => ({ label: o.summary, cost_text: o.costText, time_span: o.timeSpan, risk: o.risk, recommended: o.recommended }));
  return { ok: true, day, conflicts, locked, plan: { plan_key: got.listKey, options, reason: got.options.find((o) => o.recommended)?.summary ?? options[0]?.label ?? "", applied: got.asked > 0 } };
}

/** The tap is the approval. A key the card did not return for this user is refused before anything is sent. */
export async function dayPlanApply(sb: SupabaseClient, userId: string, input: { day?: unknown; plan_key?: unknown; option_index?: unknown }, tz = "UTC", act: Act = noAct): Promise<{ ok: boolean; error?: string; reply?: string }> {
  const day = typeof input.day === "string" ? input.day : new Date().toLocaleDateString("en-CA", { timeZone: zone(tz) });
  if (await dayLocked(sb, userId, tz)) return { ok: false, error: "locked" };
  const { got } = await read(sb, userId, day);
  if (!got || typeof input.plan_key !== "string" || input.plan_key !== got.listKey) return { ok: false, error: "plan_changed" };
  const reply = await execFamilyDay(sb, userId, { action: "apply", day, plan_key: got.listKey, option: Number(input.option_index ?? 1) }, { ...freshContext(userId), said: "موافق" }, undefined, act);
  return { ok: !reply.startsWith("مرفوض"), reply };
}

/** «اتعملت» / «ماقدرتش» on the app's own part. The RPC refuses a part that is not [userId]'s; userId is from the JWT. */
export async function dayPlanAnswer(sb: SupabaseClient, userId: string, input: { handoff_id?: unknown; answer?: unknown }): Promise<{ ok: boolean; error?: string; status?: string; confirmed?: boolean }> {
  const { handoff_id: id, answer } = input;
  if (typeof id !== "string" || !id || (answer !== "done" && answer !== "cant")) return { ok: false, error: "invalid_input" };
  const { data, error } = await sb.rpc("zad_day_plan_answer_service", { p_user: userId, p_handoff: id, p_answer: answer });
  const out = data as { ok?: boolean; status?: string; reason?: string } | null;
  if (error || out?.ok !== true) return { ok: false, error: out?.reason ?? "failed" };
  // Every «done» this function returns has done_at set.
  return { ok: true, status: out.status, confirmed: out.status === "done" };
}

// shortcut: a wording guess, not the model's intent; a missed ask just gets the ordinary locked reply.
const DAY_PLAN_ASK = /(خطة|خطه|رتب|ترتيب|جدول|نظم).{0,25}(يوم|اليوم|النهارد[هة]|بكر[هة])/u;
export const isDayPlanAsk = (text: string): boolean => DAY_PLAN_ASK.test(text);

/** The locked chat/Telegram reply for a day-plan ask: the clashes (free) and the one line saying the full plan needs an ad. */
export async function lockedDayPlanReply(sb: SupabaseClient, userId: string, tz = "UTC", text = ""): Promise<string | null> {
  const day = new Date(Date.now() + (/بكر[هة]/u.test(text) ? 864e5 : 0)).toLocaleDateString("en-CA", { timeZone: zone(tz) });
  const { got } = await read(sb, userId, day);
  if (!got?.collisions.length) return null;
  return `${got.collisions.map((c) => `• ${c}`).join("\n")}\nالخطة الكاملة محتاجة إعلان، باقتك خلصت.`;
}
