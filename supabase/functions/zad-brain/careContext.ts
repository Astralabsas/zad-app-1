// 2.10: متابعة الحالات المزمنة. القارئ الوحيد (مع healthContext.ts وshoppingHealthAllergy.ts) لـzad_health_context
// (glucose_privacy_test.ts). خلف ZAD_CARE_PLANS (مقفول افتراضياً). للشخص نفسه بس: ماتتبعتش لحد في العيلة.
// مابتقول جرعة ولا رقم ولا تشخيص: كل جملة «اسأل دكتورك»، وكلام الموديل عنها بيعدّي على glucoseGuard زي أي كلام صحي.
import { carePromptBlock, careNudge, checkDef, dueChecks } from "../_shared/carePlans.ts";

// deno-lint-ignore no-explicit-any
type Db = any;

export const careEnabled = (): boolean => Deno.env.get("ZAD_CARE_PLANS") === "1";

const MUTE_DAYS = 60;

/** One care card a week; two dismissed in the window silence it (the person said no). */
export function careReminderMuted(recent: Array<{ created_at: string; status: string }>, dayMs: number): boolean {
  if (recent.filter((r) => r.status === "dismissed").length >= 2) return true;
  return recent.some((r) => Date.parse(r.created_at) >= dayMs - 7 * 86_400_000);
}

const TODAY_RE = /^\d{4}-\d{2}-\d{2}$/;

export async function loadCareRaw(sb: Db, userId: string): Promise<{ conditions: string[]; rows: Array<{ check_key: string; last_done: string | null }> } | null> {
  const [ctx, checks] = await Promise.all([
    sb.from("zad_health_context").select("condition").eq("user_id", userId),
    sb.from("zad_care_checks").select("check_key,last_done").eq("user_id", userId),
  ]);
  if (ctx.error || checks.error) return null;
  return { conditions: (ctx.data ?? []).map((r: { condition: string }) => r.condition), rows: checks.data ?? [] };
}

/** "" when the flag is off, nothing is declared, or a read failed (never block a reply for this). */
export async function carePromptFor(sb: Db, userId: string, today: string): Promise<string> {
  if (!careEnabled() || !userId) return "";
  try {
    const raw = await loadCareRaw(sb, userId);
    return raw ? carePromptBlock(raw.conditions, raw.rows, today) : "";
  } catch (e) {
    console.warn("[care] prompt failed:", e instanceof Error ? e.message : e);
    return "";
  }
}

/** Tool: record_care_check {check_key, done_on}. Writes the caller's own row only; the key must be in the catalogue. */
export async function recordCareCheck(sb: Db, userId: string, input: Record<string, unknown>, today: string): Promise<string> {
  if (!careEnabled()) return "مرفوض: المتابعة الصحية مش متاحة دلوقتي.";
  const key = String(input.check_key ?? "");
  const found = checkDef(key);
  if (!found) return "مرفوض: المتابعة دي مش معروفة. ماتسجّلش حاجة.";
  const on = String(input.done_on ?? today).slice(0, 10);
  if (!TODAY_RE.test(on) || on > today || Date.parse(on) < Date.parse(today) - 3650 * 86_400_000) {
    return "مرفوض: التاريخ مش مظبوط. اسأل العميل عن التاريخ.";
  }
  const { error } = await sb.from("zad_care_checks").upsert({
    user_id: userId, condition: found.condition, check_key: key, last_done: on,
    every_days: found.def.everyDays, updated_at: new Date().toISOString(),
  }, { onConflict: "user_id,check_key" });
  if (error) return "مرفوض: ماتسجّلتش، جرّب تاني.";
  return `سجّلت ${key} بتاريخ ${on}`;
}

/**
 * Nightly: at most one care card per person per 7 days, only for an overdue check the person has an answer on or never gave.
 * Written as a pending home-card insight (the existing path), not a push. Returns true when a card was written.
 */
export async function careNightly(sb: Db, userId: string, today: string): Promise<boolean> {
  if (!careEnabled()) return false;
  const raw = await loadCareRaw(sb, userId);
  if (!raw || raw.conditions.length === 0) return false;
  const nudge = careNudge(dueChecks(raw.conditions, raw.rows, today));
  if (!nudge) return false;
  const day = Date.parse(`${today}T00:00:00Z`);
  const since = new Date(day - MUTE_DAYS * 86_400_000).toISOString();
  const { data: recent, error: readErr } = await sb.from("zad_insights").select("created_at,status")
    .eq("user_id", userId).eq("action_type", "care_check").gte("created_at", since);
  if (readErr) return false;
  // 3.9: two dismissals in 60 days mute the reminder; otherwise at most one a week.
  if (careReminderMuted(recent ?? [], day)) return false;
  const { error } = await sb.from("zad_insights").upsert({
    user_id: userId, kind: "insight", surface: "home_card", priority: "normal",
    title: nudge.title, body: nudge.body, action_type: "care_check",
    dedupe_key: `care_check:${today}`, status: "pending",
  }, { onConflict: "user_id,dedupe_key", ignoreDuplicates: true });
  if (error) {
    console.warn("[care] nightly card not written:", error.message);
    return false;
  }
  return true;
}
