// execMemberHandoff.ts — 8.1: «فكّر أحمد بالدرس الساعة ٥». remind_member { to, text, at? } بيسجّل تسليم لوكيل المستلم
// (zad_agent_handoffs) ولا بيبعت حاجة وقتها؛ deliverDueHandoffs (كرون كل ٥ دقايق) هو اللي بيوصّله للمستلم لوحده.
// ورا ZAD_FAMILY_MESH. الـI/O ورا HandoffPort / HandoffDeliveryPort عشان التست يشتغل من غير قاعدة بيانات.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AgentHandoffRecord, buildMemberAgentHandoff, familyMeshEnabled, type HandoffDomain, type MeshMember } from "../_shared/familyAgentMesh.ts";
import { isSurprise, RELAY_TEXT_MAX, spoilsSurprise } from "./execFamilyRelay.ts";
import { pushToDevice, pushToTelegram } from "./push.ts";
import { isQuietHourIn, localHourIn, quietWindowOf } from "./shared.ts";

/** نبعت التذكير قبل الميعاد بساعة: وقت يكفي المستلم يتحرك. */
export const HANDOFF_LEAD_MS = 3_600_000;
/** تسليم عدّى ميعاده بأكتر من ١٢ ساعة بقى كلام قديم: بنقفله بدل ما يوصل متأخر. */
export const HANDOFF_STALE_MS = 12 * 3_600_000;
const MAX_AHEAD_MS = 30 * 86_400_000;

export interface HandoffPort {
  /** أعضاء بيت المنادي بس (مش أي بيت تاني). null = مش في عيلة. */
  household(userId: string): Promise<{ sender: MeshMember; members: MeshMember[] } | null>;
  insert(row: AgentHandoffRecord): Promise<string | null>;
}

const MONEY = /فلوس|مصروف|ادفع|دفع|سدد|حول|قسط|فاتور|اشتر/;
const HEALTH = /دوا|علاج|جرعه|دكتور|تحليل|(قيس|قياس) (ال)?(سكر|ضغط)/;
// «صحّي» أمر بس: «تأمين صحي» و«الصحيح» مش منبه.
const ALARM = /منبه|^صحي(\s|$)|(^|\s)صحي(ني|نا|ه|ها|هم)(\s|$)/;
const plain = (s: string) => s.replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/[\u064B-\u0652]/g, "");

function domainOf(text: string): { domain: HandoffDomain; alarm: boolean } {
  const t = plain(text);
  if (ALARM.test(t)) return { domain: "alarm", alarm: true };
  if (MONEY.test(t)) return { domain: "financial", alarm: false };
  if (HEALTH.test(t)) return { domain: "medical", alarm: false };
  return { domain: "reminder", alarm: false };
}

/** اللحظة اللي التسليم يتبعت فيها: قبل الميعاد بساعة، أو دلوقتي لو الميعاد أقرب من كده. */
export function handoffDeliverAt(atMs: number | null, nowMs: number): number {
  return atMs === null ? nowMs : Math.max(nowMs, atMs - HANDOFF_LEAD_MS);
}

export async function execRemindMember(userId: string, input: any, port: HandoffPort, nowMs = Date.now()): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: تذكير فرد من العيلة مش متاح دلوقتي.";
  const to = typeof input?.to === "string" ? input.to.trim() : "";
  const text = typeof input?.text === "string" ? input.text.trim() : "";
  if (!to || !text) return "مرفوض: الاسم والتذكير لازم يتحددوا.";
  if (text.length > RELAY_TEXT_MAX) return `مرفوض: التذكير أطول من ${RELAY_TEXT_MAX} حرف.`;
  let atMs: number | null = null;
  if (input?.at !== undefined && input?.at !== null && input?.at !== "") {
    atMs = Date.parse(String(input.at));
    if (!Number.isFinite(atMs) || atMs < nowMs - 300_000 || atMs > nowMs + MAX_AHEAD_MS) {
      return "مرفوض: الميعاد لازم يبقى جاي خلال ٣٠ يوم بصيغة ISO مع الـoffset.";
    }
  }
  const home = await port.household(userId);
  if (!home) return "العميل مش في عيلة على زاد — الأداة دي للعيلات بس.";

  const { domain, alarm } = domainOf(text);
  const built = buildMemberAgentHandoff({
    sender: home.sender, members: home.members, targetHint: to, message: text,
    handoffKind: alarm ? "alarm_request" : "reminder", domain,
    ...(atMs !== null ? { scheduledAtIso: new Date(atMs).toISOString() } : {}),
    enableCalmMediation: input?.as_is !== true,
    extraPayload: { deliver_at: new Date(handoffDeliverAt(atMs, nowMs)).toISOString() },
  });
  if (!built.ok) {
    return built.reason === "ambiguous_target" || built.reason === "no_target"
      ? `${built.reason === "no_target" ? "no_partner" : "ambiguous"}: ${built.messageAr} اسأل العميل ومتخمّنش.`
      : built.messageAr;
  }
  if (alarm) return "مرفوض: ضبط منبه على موبايل حد تاني لسه مش متاح. اعرض تذكير عادي.";
  if (built.mediation) {
    return `calmer: ماتسجّلتش لسه. الكلام ممكن يجرح. اعرض على العميل الصيغة دي: «${built.mediation.suggestedText}» واسأله: ` +
      "يسجّلها، ولا كلامه زي ما هو (وقتها نادي الأداة بـas_is=true)، ولا يلغي. ماتختارش عنه.";
  }
  const t = built.target;
  if (isSurprise(text) && spoilsSurprise(text, [to, t.alias, t.label, ...(t.aliases ?? [])])) {
    return `surprise: التذكير عن مفاجأة ${to} ورايح له هو — ماتسجّلش. اسأل العميل يقصد مين.`;
  }
  const err = await port.insert(built.handoff);
  if (err) return `مقدرتش أسجّل التذكير: ${err}`;
  const when = atMs === null ? "خلال دقايق" : handoffDeliverAt(atMs, nowMs) === nowMs
    ? "خلال دقايق"
    : `قبل ${String(input.at).slice(0, 16).replace("T", " ")} بحوالي ساعة`;
  return `scheduled: اتجدول لـ${t.alias ?? to} (${when}) — **لسه ماوصلش**، هيوصله لوحده على وكيله في حدود ساعات هدوءه. ماتقولش إنه وصل.`;
}

export function supabaseHandoffPort(sb: SupabaseClient): HandoffPort {
  return {
    async household(userId) {
      const { data: me } = await sb.from("family_members").select("family_id,role,member_kind,birth_year,alias")
        .eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      const m = me as { family_id?: string; role?: string | null; member_kind?: string | null; birth_year?: number | null; alias?: string | null } | null;
      if (!m?.family_id) return null;
      // البيت نفسه بس: zad_family_partners بترجّع أعضاء عيلة المنادي وبس.
      const { data } = await sb.rpc("zad_family_partners", { p_user: userId });
      const rows = (data ?? []) as Array<{ user_id: string; member_id: string; alias: string | null; role: string | null; chat_id: number | string | null }>;
      const { data: traits } = await sb.from("family_members").select("user_id,member_kind,birth_year")
        .eq("family_id", m.family_id).in("user_id", rows.map((r) => r.user_id));
      const byUser = new Map(((traits ?? []) as Array<{ user_id: string; member_kind?: string | null; birth_year?: number | null }>).map((r) => [r.user_id, r]));
      const kind = (k?: string | null) => (k === "parent" || k === "child" || k === "elder" ? k : null);
      return {
        sender: { userId, memberId: "", alias: m.alias ?? null, role: m.role ?? null, chatId: null, familyId: m.family_id, memberKind: kind(m.member_kind), birthYear: m.birth_year ?? null },
        members: rows.map((r) => ({
          userId: r.user_id, memberId: r.member_id, alias: r.alias, role: r.role, chatId: r.chat_id === null ? null : Number(r.chat_id),
          familyId: m.family_id!, memberKind: kind(byUser.get(r.user_id)?.member_kind), birthYear: byUser.get(r.user_id)?.birth_year ?? null,
        })),
      };
    },
    async insert(row) {
      const { error } = await sb.from("zad_agent_handoffs").insert(row);
      return error ? error.message : null;
    },
  };
}

// ── التوصيل (كرون agent-handoffs-5min) ─────────────────────────────────────────────────────────────────

export interface DueHandoff {
  id: string; from_user_id: string; to_user_id: string; created_at: string;
  respects_quiet_hours: boolean; payload: { message?: string; deliver_at?: string | null; scheduled_at?: string | null };
}

export interface HandoffDeliveryPort {
  pending(limit: number, nowIso: string): Promise<DueHandoff[]>;
  /** pending → delivered بشرط status=pending: true لو الصف ده بتاعنا (تشغيلتين مايبعتوش مرتين). */
  claim(id: string, nowIso: string): Promise<boolean>;
  /** delivered → pending لو مفيش حاجة اتبعتت. */
  release(id: string): Promise<void>;
  expire(id: string): Promise<void>;
  recipientClock(userId: string): Promise<{ tz: string; quiet(nowMs: number): boolean }>;
  senderName(userId: string): Promise<string | null>;
  /** للمستلم لوحده: "sent" أو "held" (السقف مسكه لملخص المساء) أو "none" (ولا قناة وصلت). */
  send(userId: string, title: string, body: string): Promise<"sent" | "held" | "none">;
}

export interface HandoffRunSummary { delivered: number; deferred: number; expired: number; failed: number }

/** الميعاد بتوقيت المستلم: التذكير بيوصل قبله بساعة، فمن غيره «الدرس» تتفهم دلوقتي. */
function withTime(text: string, scheduledAt: string | null | undefined, tz: string): string {
  const ms = Date.parse(scheduledAt ?? "");
  if (!Number.isFinite(ms)) return text;
  return `${text} (الميعاد ${new Intl.DateTimeFormat("ar-EG", { timeZone: tz, weekday: "long", hour: "numeric", minute: "2-digit" }).format(ms)})`;
}

export async function deliverDueHandoffs(port: HandoffDeliveryPort, nowMs = Date.now()): Promise<HandoffRunSummary> {
  const out: HandoffRunSummary = { delivered: 0, deferred: 0, expired: 0, failed: 0 };
  for (const h of await port.pending(50, new Date(nowMs).toISOString())) {
    const dueMs = Date.parse(h.payload?.deliver_at ?? "") || Date.parse(h.created_at);
    if (dueMs > nowMs) continue;
    const text = String(h.payload?.message ?? "").trim();
    const eventMs = Date.parse(h.payload?.scheduled_at ?? "") || dueMs;
    if (!text || nowMs - eventMs > HANDOFF_STALE_MS) { await port.expire(h.id); out.expired++; continue; }
    const clock = await port.recipientClock(h.to_user_id);
    if (h.respects_quiet_hours && clock.quiet(nowMs)) { out.deferred++; continue; }
    if (!await port.claim(h.id, new Date(nowMs).toISOString())) continue;
    try {
      const from = await port.senderName(h.from_user_id);
      const r = await port.send(h.to_user_id, from ? `تذكير من ${from}` : "تذكير من العيلة", withTime(text, h.payload?.scheduled_at, clock.tz));
      if (r === "none") { await port.release(h.id); out.failed++; } else out.delivered++;
    } catch (e) {
      console.error("[handoff] send failed:", e instanceof Error ? e.message : e);
      await port.release(h.id).catch(() => {});
      out.failed++;
    }
  }
  return out;
}

export function supabaseDeliveryPort(sb: SupabaseClient): HandoffDeliveryPort {
  return {
    async pending(limit, nowIso) {
      const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,created_at,respects_quiet_hours,payload")
        .eq("status", "pending").in("handoff_kind", ["reminder", "calm_relay"])
        // المستحق بس: تذكيرات الشهر الجاي ماتاخدش مكان اللي ميعاده دلوقتي. deliver_at مكتوب UTC بنفس الصيغة (toISOString).
        .lte("payload->>deliver_at", nowIso).order("created_at").limit(limit);
      return (data ?? []) as DueHandoff[];
    },
    async claim(id, nowIso) {
      const { data } = await sb.from("zad_agent_handoffs").update({ status: "delivered", delivered_at: nowIso })
        .eq("id", id).eq("status", "pending").select("id");
      return (data ?? []).length === 1;
    },
    async release(id) {
      await sb.from("zad_agent_handoffs").update({ status: "pending", delivered_at: null }).eq("id", id).eq("status", "delivered");
    },
    async expire(id) {
      await sb.from("zad_agent_handoffs").update({ status: "expired" }).eq("id", id).eq("status", "pending");
    },
    async recipientClock(userId) {
      const { data: u } = await sb.from("zad_users").select("country,timezone,sleep_bed,sleep_wake").eq("id", userId).maybeSingle();
      const r = u as { country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
      let tz = r?.timezone || "";
      if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: r?.country ?? null })).data ?? "") || "Africa/Cairo";
      const win = quietWindowOf(r?.sleep_bed, r?.sleep_wake);
      return { tz, quiet: (nowMs) => isQuietHourIn(localHourIn(tz, nowMs), win) };
    },
    async senderName(userId) {
      const { data } = await sb.from("family_members").select("alias").eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      return (data as { alias?: string | null } | null)?.alias ?? null;
    },
    async send(userId, title, body) {
      const pushed = await pushToDevice(sb, userId, title, body, undefined, false, { critical: false });
      if (pushed === "capped") return "held";
      const tg = await pushToTelegram(userId, title, body);
      return pushed === "sent" || tg === "delivered" ? "sent" : "none";
    },
  };
}
