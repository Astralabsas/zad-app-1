// execMemberHandoff.ts — 8.1: «فكّر أحمد بالدرس الساعة ٥». remind_member { to, text, at? } بيسجّل تسليم لوكيل المستلم
// (zad_agent_handoffs) ولا بيبعت حاجة وقتها؛ deliverDueHandoffs (كرون كل ٥ دقايق) هو اللي بيوصّله للمستلم لوحده.
// ورا ZAD_FAMILY_MESH. الـI/O ورا HandoffPort / HandoffDeliveryPort عشان التست يشتغل من غير قاعدة بيانات.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AgentHandoffRecord, buildCaretakerBindQuestion, buildMemberAgentHandoff, familyMeshEnabled, isMinorMeshMember, type HandoffDomain, type MeshMember } from "../_shared/familyAgentMesh.ts";
import { isSurprise, RELAY_TEXT_MAX, spoilsSurprise } from "./execFamilyRelay.ts";
import { nativeAlarmEnabled } from "./nativeAlarm.ts";
import { pushToDevice, pushToTelegram } from "./push.ts";
import { isQuietHourIn, localHourIn, quietWindowOf } from "./shared.ts";

/** نبعت التذكير قبل الميعاد بساعة: وقت يكفي المستلم يتحرك. */
export const HANDOFF_LEAD_MS = 3_600_000;
/** تسليم عدّى ميعاده بأكتر من ١٢ ساعة بقى كلام قديم: بنقفله بدل ما يوصل متأخر. */
export const HANDOFF_STALE_MS = 12 * 3_600_000;
/** منبه الموبايل ساعة ودقيقة من غير يوم، فبيرن في أقرب مرة: السؤال يوصل قبله بأقل من ٢٤ ساعة عشان مايرنش يوم غلط. */
export const ALARM_ASK_LEAD_MS = 20 * 3_600_000;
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
// «خد» برّه: «خد دواك» تذكير صحي مش مشوار.
const ERRAND = /(^|\s)(هات|جيب|اشتري|وصل|روح|نزل)(\s|$)/;

/** تطبيع عربي بسيط (همزات، ة، ى، تشكيل) للمقارنة. */
export const plainAr = (s: string) => s.replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/[\u064B-\u0652]/g, "");

function domainOf(text: string): { domain: HandoffDomain; alarm: boolean; errand: boolean } {
  const t = plainAr(text);
  if (ALARM.test(t)) return { domain: "alarm", alarm: true, errand: false };
  // المشوار نوع بس: «روح ادفع القسط» يفضل financial ومحمي.
  const errand = ERRAND.test(t);
  if (MONEY.test(t)) return { domain: "financial", alarm: false, errand };
  if (HEALTH.test(t)) return { domain: "medical", alarm: false, errand };
  return { domain: "reminder", alarm: false, errand };
}

/** اللحظة اللي التسليم يتبعت فيها: قبل الميعاد بساعة، أو دلوقتي لو الميعاد أقرب من كده. */
export function handoffDeliverAt(atMs: number | null, nowMs: number, alarm = false): number {
  return atMs === null ? nowMs : Math.max(nowMs, atMs - (alarm ? ALARM_ASK_LEAD_MS : HANDOFF_LEAD_MS));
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

  const { domain, alarm, errand } = domainOf(text);
  const built = buildMemberAgentHandoff({
    sender: home.sender, members: home.members, targetHint: to, message: text,
    handoffKind: errand ? "errand" : (alarm ? "alarm_request" : "reminder"), domain,
    ...(atMs !== null ? { scheduledAtIso: new Date(atMs).toISOString() } : {}),
    enableCalmMediation: input?.as_is !== true,
    extraPayload: { deliver_at: new Date(handoffDeliverAt(atMs, nowMs, alarm)).toISOString() },
  });
  if (!built.ok) {
    return built.reason === "ambiguous_target" || built.reason === "no_target"
      ? `${built.reason === "no_target" ? "no_partner" : "ambiguous"}: ${built.messageAr} اسأل العميل ومتخمّنش.`
      : built.messageAr;
  }
  // منبه لحد تاني: طلب بس، والمستلم هو اللي يوافق على بوته (answer_member_alarm) قبل أي ضبط.
  if (alarm && (!nativeAlarmEnabled() || atMs === null)) return "مرفوض: ضبط منبه على موبايل حد تاني محتاج الوقت وإن المنبّه يكون متاح. اعرض تذكير عادي.";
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
  const when = atMs === null || handoffDeliverAt(atMs, nowMs, alarm) === nowMs
    ? "خلال دقايق"
    : `قبل ${String(input.at).slice(0, 16).replace("T", " ")} بحوالي ${alarm ? "٢٠ ساعة" : "ساعة"}`;
  if (alarm) return `scheduled: طلب المنبه لـ${t.alias ?? to} اتسجّل، وهيتسأل ${when} — **ماينضبطش غير بموافقته**. ماتقولش إن المنبه اتظبط.`;
  if (errand) return `scheduled: طلب «${text}» اتبعت لـ${t.alias ?? to}، وهيرد بنعم أو لأ — ماتقولش إنه وافق.`;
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

/**
 * 8.1: بعد ميعاد اتسجّل لفرد تاني من البيت، سؤال ربط واحد («أفكّره، أظبط له منبه…»). لازم الاسم يطابق فرد واحد بالظبط، ومن غيره سكوت.
 * مرة واحدة لكل ميعاد: بتتنادى بس لما الميعاد يتسجّل فعلاً (المكرر بيرجع قبلها)، وللعميل نفسه مفيش حاجة.
 */
export async function appointmentBindOffer(
  userId: string, forPerson: string | null, appt: { title: string; kind?: string; timeLabel?: string }, port: HandoffPort,
): Promise<string> {
  if (!forPerson || !familyMeshEnabled()) return "";
  const home = await port.household(userId);
  if (!home) return "";
  const want = plainAr(forPerson).trim();
  const same = home.members.filter((m) => m.userId !== userId && plainAr(String(m.alias ?? "")).trim() === want);
  if (same.length !== 1) return "";
  // السؤال للعميل نفسه (هو اللي بيرد)، فهو الوحيد اللي بيتحط مكان «ولي الأمر».
  const q = buildCaretakerBindQuestion(
    { kind: appt.kind === "medical" ? "doctor" : "appointment", subjectName: same[0].alias ?? forPerson, subjectMemberId: same[0].memberId, title: appt.title, timeLabel: appt.timeLabel },
    [home.sender],
  );
  if (!q) return "";
  return `\nاسأل العميل السؤال ده بس، مرة واحدة ومن غير ما تكرره: «${q.questionAr}». لو وافق: «أفكّره» ⇒ remind_member، «منبه» ⇒ remind_member والنص فيه كلمة «منبه» مع at، «السواق» ⇒ assign_driver_trip.`;
}

// ── التوصيل (كرون agent-handoffs-5min) ─────────────────────────────────────────────────────────────────

export interface DueHandoff {
  id: string; from_user_id: string; to_user_id: string; created_at: string;
  respects_quiet_hours: boolean; handoff_kind?: string; payload: { message?: string; deliver_at?: string | null; scheduled_at?: string | null; child_name?: string };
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
    const isAlarm = h.handoff_kind === "alarm_request";
    const isErrand = h.handoff_kind === "errand";
    // طلب المنبه اللي ميعاده عدّى مالوش لازمة، مش بعد ١٢ ساعة.
    if (!text || (isAlarm ? nowMs >= eventMs : nowMs - eventMs > HANDOFF_STALE_MS)) { await port.expire(h.id); out.expired++; continue; }
    const clock = await port.recipientClock(h.to_user_id);
    if (h.respects_quiet_hours && clock.quiet(nowMs)) { out.deferred++; continue; }
    if (!await port.claim(h.id, new Date(nowMs).toISOString())) continue;
    try {
      const from = await port.senderName(h.from_user_id);
      const body = withTime(text, h.payload?.scheduled_at, clock.tz);
      // 8.5: الوالد التاني: اسم المرسل واسم الطفل بس.
      const child = h.handoff_kind === "coparent_sync" ? String(h.payload?.child_name ?? "").trim() : "";
      const r = h.handoff_kind === "coparent_sync"
        ? await port.send(h.to_user_id, `${from ?? "الوالد التاني"}${child ? ` — عن ${child}` : ""}`, body)
        : isAlarm
        ? await port.send(h.to_user_id, `${from ?? "حد من العيلة"} عايز يظبط لك منبه`, `${body}. رد على زاد بنعم أو لأ: مش هيتظبط من غير موافقتك.`)
        : isErrand
        ? await port.send(h.to_user_id, `${from ?? "حد من العيلة"} محتاج منك حاجة`, `${body}. رد على زاد: هتقدر؟`)
        : await port.send(h.to_user_id, from ? `تذكير من ${from}` : "تذكير من العيلة", body);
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
      const kinds = nativeAlarmEnabled()
        ? ["reminder", "calm_relay", "coparent_sync", "alarm_request", "errand"]
        : ["reminder", "calm_relay", "coparent_sync", "errand"];
      const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,created_at,respects_quiet_hours,handoff_kind,payload")
        .eq("status", "pending").in("handoff_kind", kinds)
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

// ── موافقة المستلم على طلب المنبه ──────────────────────────────────────────────────────────────────

export interface AlarmAskRow { id: string; status: string; payload: { message?: string; scheduled_at?: string | null } }

export interface AlarmAnswerPort {
  /** الصف لو المستلم هو المنادي وطلب منبه بس. */
  get(id: string, userId: string): Promise<AlarmAskRow | null>;
  /** تحويل مشروط من from (والرجوع لـdelivered لو الضبط فشل): true لو الصف ده بتاعنا (الرد مرة واحدة). */
  settle(id: string, userId: string, from: string, to: "accepted" | "declined" | "expired" | "delivered"): Promise<boolean>;
}

/** الساعة والدقيقة بتوقيت المستلم نفسه، مش توقيت اللي طلب. */
function hourMinuteIn(tz: string, ms: number): { hour: number; minute: number } {
  const p = new Intl.DateTimeFormat("en-GB", { timeZone: tz, hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).formatToParts(ms);
  const n = (t: string) => Number(p.find((x) => x.type === t)?.value);
  return { hour: n("hour"), minute: n("minute") };
}

/** answer_member_alarm { id, accept }: المستلم لوحده، مرة واحدة، والضبط على موبايله هو بالأداة الموجودة. */
export async function execAnswerMemberAlarm(
  userId: string, input: any, port: AlarmAnswerPort, tz: string,
  setAlarm: (a: { hour: number; minute: number; label: string }) => Promise<string>, nowMs = Date.now(),
): Promise<string> {
  if (!familyMeshEnabled() || !nativeAlarmEnabled()) return "مرفوض: الرد على طلبات المنبه مش متاح دلوقتي.";
  const id = typeof input?.id === "string" ? input.id.trim() : "";
  if (!id || typeof input?.accept !== "boolean") return "مرفوض: رقم الطلب والرد (accept) لازم يتحددوا.";
  const row = await port.get(id, userId);
  if (!row) return "مرفوض: مفيش طلب منبه ليك بالرقم ده.";
  if (row.status !== "delivered") return "الطلب ده اتقفل قبل كده.";
  const atMs = Date.parse(row.payload?.scheduled_at ?? "");
  if (!Number.isFinite(atMs)) return "مرفوض: الطلب من غير وقت.";
  if (!input.accept) return await port.settle(id, userId, "delivered", "declined") ? "رفضت الطلب، ومفيش منبه اتظبط." : "الطلب ده اتقفل قبل كده.";
  if (atMs <= nowMs) {
    await port.settle(id, userId, "delivered", "expired");
    return "الميعاد عدّى فالطلب انتهى، ومفيش منبه اتظبط.";
  }
  if (!await port.settle(id, userId, "delivered", "accepted")) return "الطلب ده اتقفل قبل كده.";
  const res = await setAlarm({ ...hourMinuteIn(tz, atMs), label: String(row.payload?.message ?? "منبه").slice(0, 80) });
  let status = "";
  try { status = String(JSON.parse(res).status ?? ""); } catch { /* رفض نصي */ }
  if (status === "sent") return res;
  await port.settle(id, userId, "accepted", "delivered");
  return `${res}\nالمنبه ماتظبطش، والطلب لسه مفتوح: قول للعميل ويقدر يرد تاني.`;
}

export function supabaseAlarmAnswerPort(sb: SupabaseClient): AlarmAnswerPort {
  return {
    async get(id, userId) {
      const { data } = await sb.from("zad_agent_handoffs").select("id,status,payload")
        .eq("id", id).eq("to_user_id", userId).eq("handoff_kind", "alarm_request").maybeSingle();
      return (data as AlarmAskRow | null) ?? null;
    },
    async settle(id, userId, from, to) {
      const { data } = await sb.from("zad_agent_handoffs").update({ status: to })
        .eq("id", id).eq("to_user_id", userId).eq("status", from).select("id");
      return (data ?? []).length === 1;
    },
  };
}

/** سطر للـsnapshot: طلبات المنبه اللي اتبعتت للعميل وهو لسه ماردش، عشان بوته يعرف يسأله ويرد. */
export async function pendingAlarmAsks(sb: SupabaseClient, userId: string, names: Map<string, string>, nowMs = Date.now()) {
  if (!familyMeshEnabled() || !nativeAlarmEnabled()) return [];
  const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,payload")
    .eq("to_user_id", userId).eq("handoff_kind", "alarm_request").eq("status", "delivered").order("created_at").limit(3);
  return ((data ?? []) as Array<{ id: string; from_user_id: string; payload: { message?: string; scheduled_at?: string } }>)
    .filter((r) => Date.parse(r.payload?.scheduled_at ?? "") > nowMs)
    .map((r) => ({
      id: r.id, from: names.get(r.from_user_id) ?? "فرد من العيلة", text: r.payload.message ?? "", at: r.payload.scheduled_at,
      ask: "طلب منبه على موبايل العميل: اسأله نعم ولا لأ، وبعد جوابه نادي answer_member_alarm بالـid. ماتظبطش من غير موافقته.",
    }));
}

// ── موافقة المستلم على طلبات العيلة (Errands) ───────────────────────────────────────────────────────

export interface RequestRow {
  id: string; status: string; from_user_id: string; payload: { message?: string; domain?: string; declined_by?: string[] };
  family_id?: string; subject_person_id?: string | null;
}

const MAX_REROUTES = 2;
// الأوامر المالية والطبية مابتتحولش لحد تاني: ماينفعش نوسّع مين يشوفها.
const NO_REROUTE_DOMAINS = new Set(["financial", "finance", "money", "budget", "medical", "health", "medicine", "pharmacy"]);

export interface RequestAnswerPort {
  get(id: string, userId: string): Promise<RequestRow | null>;
  settle(id: string, userId: string, from: string, to: "accepted" | "declined"): Promise<boolean>;
  name(userId: string): Promise<string | null>;
  notify(userId: string, title: string, body: string): Promise<void>;
  /** أعضاء بيت المستخدم (المنادي نفسه ممكن يكون فيهم). */
  members(userId: string): Promise<MeshMember[]>;
  insert(row: AgentHandoffRecord): Promise<string | null>;
}

export async function execAnswerMemberRequest(userId: string, input: any, port: RequestAnswerPort): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
  const id = typeof input?.id === "string" ? input.id.trim() : "";
  if (!id || typeof input?.accept !== "boolean") return "مرفوض: رقم الطلب والرد (accept) لازم يتحددوا.";
  const row = await port.get(id, userId);
  if (!row) return "مرفوض: مفيش طلب ليك بالرقم ده.";
  if (row.status !== "delivered") return "الطلب ده اتقفل قبل كده.";

  const me = await port.name(userId);
  const message = row.payload?.message ?? "";
  if (input.accept) {
    if (!await port.settle(id, userId, "delivered", "accepted")) return "الطلب ده اتقفل قبل كده.";
    await port.notify(row.from_user_id, `${me ?? "حد من العيلة"} وافق`, `هيعمل: ${message}`);
    return "accepted: قولتله إنك هتعملها.";
  }
  if (!await port.settle(id, userId, "delivered", "declined")) return "الطلب ده اتقفل قبل كده.";
  const who = me ?? "حد من العيلة";
  // إعادة التوجيه: طلب errand بس، لبالغ تاني في البيت، مش المرسل ولا حد رفضه قبل كده، وبحد أقصى مرتين.
  const declinedBy = [...(row.payload?.declined_by ?? []), userId];
  const domain = String(row.payload?.domain ?? "reminder").toLowerCase();
  if (declinedBy.length <= MAX_REROUTES && !NO_REROUTE_DOMAINS.has(domain) && row.family_id) {
    const next = (await port.members(userId)).find((m) =>
      m.userId !== userId && m.userId !== row.from_user_id && !declinedBy.includes(m.userId) && !isMinorMeshMember(m));
    if (next) {
      const err = await port.insert({
        family_id: row.family_id, from_user_id: row.from_user_id, to_user_id: next.userId,
        subject_person_id: row.subject_person_id ?? null, handoff_kind: "errand",
        payload: { ...row.payload, declined_by: declinedBy }, mediation_suggested_text: null,
        status: "pending", cross_home_child_only: false, respects_quiet_hours: true,
      });
      if (!err) {
        await port.notify(row.from_user_id, `${who} مش هيقدر`, `${message}. بعتّها لـ${next.alias ?? "فرد تاني"}.`);
        return `declined: قولتله إنك مش هتقدر، وبعتّ الطلب لـ${next.alias ?? "فرد تاني من العيلة"}.`;
      }
    }
  }
  await port.notify(row.from_user_id, `${who} مش هيقدر`, `${message}. تحب تطلبها من حد تاني؟`);
  return "declined: قولتله إنك مش هتقدر، ومفيش حد تاني متاح يتبعتله الطلب.";
}

export function supabaseRequestAnswerPort(sb: SupabaseClient): RequestAnswerPort {
  return {
    async get(id, userId) {
      const { data } = await sb.from("zad_agent_handoffs").select("id,status,from_user_id,payload,family_id,subject_person_id")
        .eq("id", id).eq("to_user_id", userId).eq("handoff_kind", "errand").maybeSingle();
      return (data as RequestRow | null) ?? null;
    },
    async settle(id, userId, from, to) {
      const { data } = await sb.from("zad_agent_handoffs").update({ status: to })
        .eq("id", id).eq("to_user_id", userId).eq("status", from).select("id");
      return (data ?? []).length === 1;
    },
    async name(userId) {
      const { data } = await sb.from("family_members").select("alias").eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      return (data as { alias?: string | null } | null)?.alias ?? null;
    },
    async members(userId) { return (await supabaseHandoffPort(sb).household(userId))?.members ?? []; },
    async insert(row) { return await supabaseHandoffPort(sb).insert(row); },
    async notify(userId, title, body) {
      await pushToDevice(sb, userId, title, body, undefined, false, { critical: false }).catch(() => {});
      await pushToTelegram(userId, title, body).catch(() => {});
    },
  };
}

export async function pendingRequests(sb: SupabaseClient, userId: string, names: Map<string, string>, _nowMs = Date.now()) {
  if (!familyMeshEnabled()) return [];
  const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,payload")
    .eq("to_user_id", userId).eq("handoff_kind", "errand").eq("status", "delivered").order("created_at").limit(3);
  return ((data ?? []) as Array<{ id: string; from_user_id: string; payload: { message?: string } }>)
    .map((r) => ({
      id: r.id, from: names.get(r.from_user_id) ?? "فرد من العيلة", text: r.payload.message ?? "",
      ask: "طلب من فرد من العيلة: اسأل العميل هيقدر ولا لأ، وبعد جوابه نادي answer_member_request بالـid.",
    }));
}
