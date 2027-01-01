// execMemberHandoff.ts — 8.1: «فكّر أحمد بالدرس الساعة ٥». remind_member { to, text, at? } بيسجّل تسليم لوكيل المستلم
// (zad_agent_handoffs) ولا بيبعت حاجة وقتها؛ deliverDueHandoffs (كرون كل ٥ دقايق) هو اللي بيوصّله للمستلم لوحده.
// ورا ZAD_FAMILY_MESH. الـI/O ورا HandoffPort / HandoffDeliveryPort عشان التست يشتغل من غير قاعدة بيانات.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AgentHandoffRecord, buildCaretakerBindQuestion, buildMemberAgentHandoff, familyMeshEnabled, type HandoffDomain, isMinorMeshMember, type MeshMember } from "../_shared/familyAgentMesh.ts";
import { expiryStep } from "../_shared/errandExpiry.ts";
import { askOwnerText } from "../_shared/agentAskText.ts";
import { errandNotice } from "../_shared/errandNotice.ts";
import { errandOutcomes } from "../_shared/errandOutcomes.ts";
import { ERRAND_ASK, pickRunner } from "../_shared/errandWhy.ts";
import { errandPlace } from "../_shared/errandPlace.ts";
import { opsApproval } from "../_shared/opsApproval.ts";
import { parseAmountEgp } from "../_shared/arabicAmount.ts";
import { pickPayer } from "../_shared/purchasePayer.ts";
import { calmGate } from "../_shared/calmGate.ts";
import { ERRAND_WORDS, parseErrandCallback } from "../_shared/errandTelegram.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { normalizeItemName, type PantryRow } from "./lowStock.ts";
import { isSurprise, RELAY_TEXT_MAX, spoilsSurprise } from "./execFamilyRelay.ts";
import { OPEN_ERRAND_STATUSES, openErrandsFrom } from "./homeState.ts";
import { onShoppingList } from "../_shared/onShoppingList.ts";
import { nativeAlarmEnabled } from "./nativeAlarm.ts";
import { pushToDevice, pushToTelegram, toInbox, tellMember } from "./push.ts";
import { MODEL_ONLY } from "./receipts.ts";
import { isQuietHourIn, localHourIn, quietWindowOf } from "./shared.ts";

/** نبعت التذكير قبل الميعاد بساعة: وقت يكفي المستلم يتحرك. */
export const HANDOFF_LEAD_MS = 3_600_000;
/** تسليم عدّى ميعاده بأكتر من ١٢ ساعة بقى كلام قديم: بنقفله بدل ما يوصل متأخر. */
export const HANDOFF_STALE_MS = 12 * 3_600_000;
/** منبه الموبايل ساعة ودقيقة من غير يوم، فبيرن في أقرب مرة: السؤال يوصل قبله بأقل من ٢٤ ساعة عشان مايرنش يوم غلط. */
export const ALARM_ASK_LEAD_MS = 20 * 3_600_000;
const MAX_AHEAD_MS = 30 * 86_400_000;

export type RunnerOutcome = ReturnType<typeof errandOutcomes>[string];

export interface HandoffPort {
  /** أعضاء بيت المنادي بس (مش أي بيت تاني). null = مش في عيلة. */
  household(userId: string): Promise<{ sender: MeshMember; members: MeshMember[] } | null>;
  insert(row: AgentHandoffRecord): Promise<string | null>;
  /** مخزن البيت. null = القراية فشلت (ساعتها الطلب بيتبعت عادي). */
  pantry?(userId: string): Promise<PantryRow[] | null>;
  /** قايمة شرا البيت اللي لسه ماتشرتش. null = القراية فشلت (ساعتها الطلب بيتبعت عادي). */
  shoppingPending?(userId: string): Promise<string[] | null>;
  /** أعداد العدل لكل فرد (مفتوح، خلّص آخر ٧ أيام، رفض نفس الصنف ٣٠ يوم). ناقص = أصفار. */
  /** مشاوير البيت اللي لسه ماخلصتش. null = القراية فشلت (ساعتها الطلب بيتبعت عادي). */
  openErrands?(familyId: string): Promise<Array<{ item: string; to: string | null }> | null>;
  /** أصحاب مسؤولية فلوس البيت السارية (zad_family_responsibilities). null/ناقص = مش معروف. */
  moneyHolders?(familyId: string): Promise<string[] | null>;
  runnerStats?(familyId: string, userIds: string[], item: string, respDomain: string): Promise<Record<string, { open: number; doneLast7d: number; declinedSameItem30d: number; holds?: boolean; outcome?: RunnerOutcome }>>;
}

/** صنف في المخزن اسمه جوه نص الطلب وكميته فوق حده (أو فوق ١): «عندكم كفاية». */
export function stockedItemIn(text: string, rows: PantryRow[]): { name: string; qty: number } | null {
  const t = ` ${normalizeItemName(plainAr(text))} `;
  for (const r of rows) {
    const name = normalizeItemName(plainAr(r.item_name ?? ""));
    const qty = Number(r.quantity), min = Number(r.low_stock_threshold ?? 1) || 1;
    if (name.length >= 2 && t.includes(` ${name} `) && Number.isFinite(qty) && qty > min) return { name: r.item_name!, qty };
  }
  return null;
}

/** مشوار مفتوح صنفه جوه نص الطلب الجديد: «اللبن متطلب من عمر خلاص». */
export function openErrandFor(text: string, open: ReadonlyArray<{ item: string; to: string | null }>): { item: string; to: string | null } | null {
  const t = ` ${normalizeItemName(plainAr(text))} `;
  return open.find((e) => {
    const name = normalizeItemName(plainAr(e.item));
    return name.length >= 2 && (t.includes(` ${name} `) || ` ${name} `.includes(t));
  }) ?? null;
}

// shortcut: المنطقة الزمنية ثابتة لأن why مابيستعملهاش غير مع مسار الشراء (لسه null)؛ نجيبها من zad_market_timezone لما المسار يشتغل.
const ERRAND_TZ = "Africa/Cairo";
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
  const errand = ERRAND.test(t) || ERRAND_ASK.test(t);
  if (MONEY.test(t)) return { domain: "financial", alarm: false, errand };
  if (HEALTH.test(t)) return { domain: "medical", alarm: false, errand };
  return { domain: "reminder", alarm: false, errand };
}

/** اللحظة اللي التسليم يتبعت فيها: قبل الميعاد بساعة، أو دلوقتي لو الميعاد أقرب من كده. */
export function handoffDeliverAt(atMs: number | null, nowMs: number, alarm = false): number {
  return atMs === null ? nowMs : Math.max(nowMs, atMs - (alarm ? ALARM_ASK_LEAD_MS : HANDOFF_LEAD_MS));
}

/** مبلغ مذكور في الطلب ⇒ opsApproval: الصرف مش بيتم من غير موافقة صاحب فلوس البيت (البوابة الفعلية awaiting_approval في الـDB، والمبلغ بيتكتب وقت الشرا). */
async function moneyNote(userId: string, text: string, input: any, familyId: string | null, port: HandoffPort): Promise<string> {
  const amount = Number(input?.amount_egp ?? parseAmountEgp(text));
  if (!Number.isFinite(amount) || amount <= 0 || !familyId || !port.moneyHolders) return "";
  const holders = (await port.moneyHolders(familyId).catch(() => null)) ?? [];
  // shortcut: حد الصرف التلقائي 0 = دايماً يسأل (مفيش إعداد حد تلقائي للبيت في الكود؛ الحد بتاع المسؤولية جوه الـDB)، نبدّله لما الإعداد يتبني.
  const gate = opsApproval({ kind: "purchase", amountEgp: amount, forUserId: userId, byUserId: userId, payerId: pickPayer(amount, holders.map((h) => ({ userId: h, holdsMoney: true, minor: false, headroomEgp: null })), userId).payerId ?? undefined }, { autoLimitEgp: 0, approverIds: holders });
  if (gate.ok) return "";
  return gate.approverIds.length
    ? ` المبلغ ${amount} جنيه (${gate.why}): الصرف مستني موافقة صاحب فلوس البيت قبل ما يتدفع.`
    : ` المبلغ ${amount} جنيه (${gate.why}): مفيش حد غير العميل يوافق، ماتقولش إن الصرف اتوافق عليه.`;
}

export async function execRemindMember(userId: string, input: any, port: HandoffPort, nowMs = Date.now()): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: تذكير فرد من العيلة مش متاح دلوقتي.";
  let to = typeof input?.to === "string" ? input.to.trim() : "";
  const text = typeof input?.text === "string" ? input.text.trim() : "";
  // مشوار من غير اسم مسموح: زاد هي اللي تختار المنفّذ بالعدل (تحت).
  if (!text || (!to && !domainOf(text).errand)) return "مرفوض: الاسم والتذكير لازم يتحددوا.";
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
  const build = (members: MeshMember[], hint: string) => buildMemberAgentHandoff({
    sender: home.sender, members, targetHint: hint, message: text,
    handoffKind: errand ? "errand" : (alarm ? "alarm_request" : "reminder"), domain,
    ...(atMs !== null ? { scheduledAtIso: new Date(atMs).toISOString() } : {}),
    enableCalmMediation: input?.as_is !== true,
    extraPayload: { deliver_at: new Date(handoffDeliverAt(atMs, nowMs, alarm)).toISOString(), ...(errand && errandPlace(text) ? { place: errandPlace(text) } : {}) },
  });
  let built = to ? build(home.members, to) : { ok: false as const, reason: "no_target" as const, messageAr: "مفيش اسم للمشوار.", candidates: undefined as MeshMember[] | undefined };
  let why = "";
  if (!built.ok && errand && (built.reason === "no_target" || built.reason === "ambiguous_target")) {
    // الغامض بيختار من المرشحين بس؛ من غير اسم بيختار من أعضاء البيت (الطفل مابيتختارش أبداً، والمرسل برا).
    const pool = (built.reason === "ambiguous_target" ? built.candidates ?? [] : home.members)
      .filter((m) => m.userId !== userId && m.alias);
    // فشل الحل = نفس سلوك قبل كده (بيسأل العميل يختار)، مش خطأ.
    let pick: ReturnType<typeof pickRunner> = null;
    try {
    const stats = await port.runnerStats?.(home.sender.familyId ?? "", pool.map((m) => m.userId), text, domain === "medical" ? "medicine" : "groceries") ?? {};
    pick = pickRunner(pool.map((m) => ({
      userId: m.userId, alias: m.alias, isMinor: isMinorMeshMember(m), canRun: true,
      // shortcut: مفيش بيانات مسار بموافقة، فـpassesNearShopAtIso دايماً null؛ نملاه لما الموافقة والمسار يتبنوا.
      passesNearShopAtIso: null,
      openErrands: stats[m.userId]?.open ?? 0, doneLast7d: stats[m.userId]?.doneLast7d ?? 0, declinedSameItem30d: stats[m.userId]?.declinedSameItem30d ?? 0,
      holdsDomain: stats[m.userId]?.holds === true, outcome: stats[m.userId]?.outcome,
    })), userId, new Date(nowMs).toISOString(), ERRAND_TZ);
    } catch { pick = null; }
    const picked = pick && pool.find((m) => m.userId === pick.userId);
    if (picked) { built = build([picked], picked.alias!); why = pick!.why; to = picked.alias!; }
  }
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
  if (errand && input?.even_if_open !== true && port.openErrands && home.sender.familyId) {
    const dup = openErrandFor(text, (await port.openErrands(home.sender.familyId)) ?? []);
    if (dup) {
      return `already_open: ماتبعتش. «${dup.item}» متطلب بالفعل${dup.to ? ` من ${dup.to}` : ""} ولسه ماخلصش. قول للعميل كده عشان ماتتشريش مرتين، ` +
        "ولو قال عايز تاني برضه نادي الأداة تاني بـeven_if_open=true.";
    }
  }
  if (errand && input?.even_if_stocked !== true && port.pantry) {
    const have = stockedItemIn(text, (await port.pantry(userId)) ?? []);
    if (have) {
      return `stocked: ماتبعتش لسه. المخزن فيه ${have.qty} ${have.name}. قول للعميل كده واسأله: لسه عايزها؟ ` +
        "لو قال أيوه نادي الأداة تاني بـeven_if_stocked=true.";
    }
  }
  if (errand && input?.even_if_listed !== true && port.shoppingPending) {
    const listed = onShoppingList(text, (await port.shoppingPending(userId)) ?? []);
    if (listed) {
      return `on_list: ماتبعتش لسه. «${listed}» مكتوب في قايمة شرا البيت ومستني اللي نازل يشتري. قول للعميل كده واسأله: يبعته مشوار دلوقتي برضه؟ ` +
        "لو قال أيوه نادي الأداة تاني بـeven_if_listed=true.";
    }
  }
  if (isSurprise(text) && spoilsSurprise(text, [to, t.alias, t.label, ...(t.aliases ?? [])])) {
    return `surprise: التذكير عن مفاجأة ${to} ورايح له هو — ماتسجّلش. اسأل العميل يقصد مين.`;
  }
  const err = await port.insert(built.handoff);
  if (err) return `مقدرتش أسجّل التذكير: ${err}`;
  const when = atMs === null || handoffDeliverAt(atMs, nowMs, alarm) === nowMs
    ? "خلال دقايق"
    : `قبل ${String(input.at).slice(0, 16).replace("T", " ")} بحوالي ${alarm ? "٢٠ ساعة" : "ساعة"}`;
  if (alarm) return `scheduled: طلب المنبه لـ${t.alias ?? to} اتسجّل، وهيتسأل ${when} — **ماينضبطش غير بموافقته**. ماتقولش إن المنبه اتظبط.`;
  if (errand) return `scheduled: طلب «${text}» اتبعت لـ${t.alias ?? to}، وهيرد بنعم أو لأ — ماتقولش إنه وافق.${await moneyNote(userId, text, input, home.sender.familyId, port)}${why ? ` اختارته زاد بالعدل: ${why}. قول للعميل السبب.` : ""}`;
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
      const rows = (data ?? []) as Array<{ user_id: string; member_id: string; alias: string | null; role: string | null; chat_id: number | string | null; household_role?: string | null }>;
      const { data: traits } = await sb.from("family_members").select("user_id,member_kind,birth_year")
        .eq("family_id", m.family_id).in("user_id", rows.map((r) => r.user_id));
      const byUser = new Map(((traits ?? []) as Array<{ user_id: string; member_kind?: string | null; birth_year?: number | null }>).map((r) => [r.user_id, r]));
      const kind = (k?: string | null) => (k === "parent" || k === "child" || k === "elder" ? k : null);
      return {
        sender: { userId, memberId: "", alias: m.alias ?? null, role: m.role ?? null, chatId: null, familyId: m.family_id, memberKind: kind(m.member_kind), birthYear: m.birth_year ?? null },
        members: rows.map((r) => ({
          userId: r.user_id, memberId: r.member_id, alias: r.alias, role: r.role, chatId: r.chat_id === null ? null : Number(r.chat_id),
          householdRole: r.household_role ?? (byUser.get(r.user_id)?.member_kind === "spouse" ? "spouse" : null),
          familyId: m.family_id!, memberKind: kind(byUser.get(r.user_id)?.member_kind), birthYear: byUser.get(r.user_id)?.birth_year ?? null,
        })),
      };
    },
    async pantry(userId) {
      const family = await householdFamilyId(sb, userId);
      const { data, error } = await sb.from("zad_inventory").select("item_name,quantity,low_stock_threshold")
        .or(householdFilter(userId, family)).limit(500);
      return error ? null : (data as PantryRow[]);
    },
    async shoppingPending(userId) {
      const family = await householdFamilyId(sb, userId);
      const { data, error } = await sb.from("zad_shopping_list").select("item_name")
        .or(householdFilter(userId, family)).eq("is_purchased", false).limit(100);
      return error ? null : ((data ?? []) as Array<{ item_name: string | null }>).map((r) => r.item_name ?? "");
    },
    async openErrands(familyId) {
      const [h, m] = await Promise.all([
        sb.from("zad_agent_handoffs").select("item_name,payload,to_user_id,status").eq("family_id", familyId)
          .eq("handoff_kind", "errand").in("status", [...OPEN_ERRAND_STATUSES]).limit(50),
        sb.from("family_members").select("user_id,alias").eq("family_id", familyId),
      ]);
      return h.error ? null : openErrandsFrom([h, m]);
    },
    async runnerStats(familyId, userIds, item, respDomain) {
      const since = new Date(Date.now() - 30 * 86_400_000).toISOString();
      const { data } = await sb.from("zad_agent_handoffs").select("id,to_user_id,status,done_at,payload")
        .eq("family_id", familyId).eq("handoff_kind", "errand").in("to_user_id", userIds).or(`status.eq.accepted,created_at.gte.${since}`).limit(500);
      const out: Record<string, { open: number; doneLast7d: number; declinedSameItem30d: number; holds?: boolean; outcome?: RunnerOutcome }> = {};
      // مسؤولية البيت كله عن المجال (مش عن شخص)، سارية ومش ملغية.
      const { data: resp } = await sb.from("zad_family_responsibilities").select("user_id")
        .eq("family_id", familyId).eq("domain", respDomain).is("subject_user", null).is("revoked_at", null)
        .or(`ends_at.is.null,ends_at.gt.${new Date().toISOString()}`).in("user_id", userIds);
      for (const r of (resp ?? []) as Array<{ user_id: string }>) (out[r.user_id] ??= { open: 0, doneLast7d: 0, declinedSameItem30d: 0 }).holds = true;
      const week = Date.now() - 7 * 86_400_000;
      for (const r of (data ?? []) as Array<{ id: string; to_user_id: string; status: string; done_at: string | null; payload: { message?: string } }>) {
        const o = out[r.to_user_id] ??= { open: 0, doneLast7d: 0, declinedSameItem30d: 0 };
        if (r.status === "accepted") o.open++;
        else if (r.status === "done" && Date.parse(r.done_at ?? "") >= week) o.doneLast7d++;
        else if (r.status === "declined" && r.payload?.message === item) o.declinedSameItem30d++;
      }
      // التعلّم من نتايج حقيقية: أي فشل في قراية السجل = من غير outcome، ومابيوقفش الإرسال.
      const ids = ((data ?? []) as Array<{ id: string }>).map((r) => r.id);
      if (ids.length) {
        const { data: log, error } = await sb.from("zad_errand_log").select("handoff_id,to_status,at")
          .in("handoff_id", ids).gte("at", since).limit(500);
        if (!error) {
          const runnerOf: Record<string, string> = {};
          for (const r of (data ?? []) as Array<{ id: string; to_user_id: string }>) runnerOf[r.id] = r.to_user_id;
          const oc = errandOutcomes((log ?? []) as Array<{ handoff_id: string; to_status: string; at: string }>, runnerOf, new Date().toISOString());
          for (const [u, o] of Object.entries(oc)) (out[u] ??= { open: 0, doneLast7d: 0, declinedSameItem30d: 0 }).outcome = o;
        }
      }
      return out;
    },
    async moneyHolders(familyId) {
      const { data, error } = await sb.from("zad_family_responsibilities").select("user_id,ends_at")
        .eq("family_id", familyId).eq("domain", "house_money").is("revoked_at", null).limit(20);
      const now = Date.now();
      return error ? null : ((data ?? []) as Array<{ user_id: string; ends_at: string | null }>)
        .filter((r) => !r.ends_at || Date.parse(r.ends_at) > now).map((r) => r.user_id);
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
  return `${MODEL_ONLY}اسأل العميل السؤال ده بس، مرة واحدة ومن غير ما تكرره: «${q.questionAr}». لو وافق: «أفكّره» ⇒ remind_member، «منبه» ⇒ remind_member والنص فيه كلمة «منبه» مع at، «السواق» ⇒ assign_driver_trip.`;
}

// ── التوصيل (كرون agent-handoffs-5min) ─────────────────────────────────────────────────────────────────

export interface DueHandoff {
  id: string; from_user_id: string; to_user_id: string; created_at: string;
  respects_quiet_hours: boolean; handoff_kind?: string; payload: { message?: string; domain?: string; deliver_at?: string | null; scheduled_at?: string | null; child_name?: string };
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
  /** errandId: بيتحط تحت الرسالة زرارين هعملها/مش هقدر على تليجرام (طلبات errand بس). */
  send(userId: string, title: string, body: string, errandId?: string, typed?: readonly string[]): Promise<"sent" | "held" | "none">;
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
    // الهدوء (calmGate) على الـerrand بس: الطلب مش بيتشال، لو مش وقته بيستنى الدورة الجاية.
    // shortcut: مفيش عدّاد يومي للتسليمات، فالسقف 99 وsentToday 0 (مالوش أثر)، ومفيش إشارة تكرار فـsameTopicLast6h=false؛ نربطهم لو اتضاف عدّاد.
    if (isErrand && calmGate({ priority: "normal", quiet: h.respects_quiet_hours && clock.quiet(nowMs), sentToday: 0, dailyCap: 99, sameTopicLast6h: false }) !== "now") { out.deferred++; continue; }
    if (!await port.claim(h.id, new Date(nowMs).toISOString())) continue;
    try {
      const from = await port.senderName(h.from_user_id);
      const body = withTime(text, h.payload?.scheduled_at, clock.tz);
      // 8.5: الوالد التاني: اسم المرسل واسم الطفل بس.
      const child = h.handoff_kind === "coparent_sync" ? String(h.payload?.child_name ?? "").trim() : "";
      const said = [text, from ?? "", child];
      const r = h.handoff_kind === "coparent_sync"
        ? await port.send(h.to_user_id, `${from ?? "الوالد التاني"}${child ? ` — عن ${child}` : ""}`, body, undefined, said)
        : isAlarm
        ? await port.send(h.to_user_id, `${from ?? "حد من العيلة"} عايز يظبط لك منبه`, `${body}. رد على زاد بنعم أو لأ: مش هيتظبط من غير موافقتك.`, undefined, said)
        : h.handoff_kind === "agent_ask"
        ? await port.send(h.to_user_id, `${from ?? "حد من العيلة"} بيسأل`, askOwnerText(from ?? "", String(h.payload?.domain ?? ""), text), undefined, said)
        : isErrand
        ? await port.send(h.to_user_id, `${from ?? "حد من العيلة"} محتاج منك حاجة`, `${body}. رد على زاد: هتقدر؟`, h.id, said)
        : await port.send(h.to_user_id, from ? `تذكير من ${from}` : "تذكير من العيلة", body, undefined, said);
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
        ? ["reminder", "calm_relay", "coparent_sync", "alarm_request", "errand", "agent_ask"]
        : ["reminder", "calm_relay", "coparent_sync", "errand", "agent_ask"];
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
    async send(userId, title, body, errandId, typed) {
      const inApp = await toInbox(sb, userId, title, body, typed);
      const pushed = await pushToDevice(sb, userId, title, body, undefined, false, { critical: false }, undefined, typed);
      if (pushed === "capped") return "held";
      const tg = await pushToTelegram(userId, title, body, undefined, undefined, false, undefined, undefined, undefined, undefined, undefined, undefined, undefined, undefined, false, errandId, typed);
      return inApp || pushed === "sent" || tg === "delivered" ? "sent" : "none";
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
  to_user_id?: string; item_name?: string | null; item_qty?: number | null;
  house_amount?: number | null; alt_item?: string | null; paid_from?: string | null;
}

export interface RequestAnswerPort {
  get(id: string, userId: string): Promise<RequestRow | null>;
  getAny?(id: string): Promise<RequestRow | null>;
  /** الرد من قاعدة البيانات (zad_errand_answer_service): نفس قواعد التطبيق بالظبط، والتحويل لحد تاني جوّاها. */
  answer(id: string, userId: string, accept: boolean): Promise<ErrandAnswer | null>;
  unavailable?(id: string, userId: string, alt: string | null): Promise<ErrandAnswer | null>;
  altAnswer?(id: string, userId: string, ok: boolean): Promise<ErrandAnswer | null>;
  done?(id: string, userId: string, paidFrom: "own" | "house", amount: number, item: string, qty: number): Promise<ErrandAnswer | null>;
  approve?(id: string, userId: string, ok: boolean): Promise<ErrandAnswer | null>;
  approvers?(familyId: string, amount: number): Promise<string[]>;
  name(userId: string): Promise<string | null>;
  notify(userId: string, title: string, body: string, typed?: readonly string[], errandId?: string): Promise<void>;
  /** لهجة اللي طلب حسب سوقه: "sa" للسعودية، غير كده "eg". */
  dialect?(userId: string): Promise<"eg" | "sa">;
}

export interface ErrandAnswer { ok: boolean; status?: string; already?: boolean; rerouted_to?: string; reason?: string; paid_from?: string }

export async function execAnswerMemberRequest(userId: string, input: any, port: RequestAnswerPort): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
  const id = typeof input?.id === "string" ? input.id.trim() : "";
  if (!id || typeof input?.accept !== "boolean") return "مرفوض: رقم الطلب والرد (accept) لازم يتحددوا.";
  const row = await port.get(id, userId);
  if (!row) return "مرفوض: مفيش طلب ليك بالرقم ده.";
  if (row.status !== "delivered" && row.status !== "pending") return "الطلب ده اتقفل قبل كده.";
  const r = await port.answer(id, userId, input.accept);
  if (!r?.ok || r.already) return "الطلب ده اتقفل قبل كده.";

  const who = (await port.name(userId)) ?? "حد من العيلة";
  const message = row.payload?.message ?? "";
  const d = await port.dialect?.(row.from_user_id) ?? "eg";
  if (input.accept) {
    await port.notify(row.from_user_id, `${who} وافق`, errandNotice({ status: "accepted", runner: who, item: message }, d) ?? "", [message, who]);
    return "accepted: قولتله إنك هتعملها.";
  }
  if (r.rerouted_to !== undefined) {
    const next = r.rerouted_to || "فرد تاني";
    await port.notify(row.from_user_id, `${who} مش هيقدر`, errandNotice({ status: "declined", runner: who, item: message, reroutedTo: next }, d) ?? "", [message, who, next]);
    return `declined: قولتله إنك مش هتقدر، وبعتّ الطلب لـ${next}.`;
  }
  await port.notify(row.from_user_id, `${who} مش هيقدر`, errandNotice({ status: "declined", runner: who, item: message }, d) ?? "", [message, who]);
  return "declined: قولتله إنك مش هتقدر، ومفيش حد تاني متاح يتبعتله الطلب.";
}

export async function execErrandUnavailable(
  userId: string, id: string, alt: string | null, port: RequestAnswerPort,
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
  const r = await port.unavailable?.(id, userId, alt);
  if (!r) return ERRAND_WORDS.reasonText();
  if (!r.ok) return ERRAND_WORDS.reasonText(r.reason);
  if (r.already) return ERRAND_WORDS.alreadyClosed;

  const row = (await port.getAny?.(id)) ?? (await port.get(id, userId));
  const who = (await port.name(userId)) ?? "حد من العيلة";
  const item = row?.item_name || row?.payload?.message || "الطلب";
  if (r.status === "alt_proposed" && row) {
    const d = await port.dialect?.(row.from_user_id) ?? "eg";
    const body = errandNotice({ status: "alt_proposed", runner: who, item, alt }, d) ?? `${item} مش موجود، ${who} لقى ${alt ?? ""}. ينفع؟`;
    await port.notify(row.from_user_id, `${who} لقى بديل`, body, [item, who, alt ?? ""], id);
    return "مستني رده على البديل";
  }
  if (row) {
    const d = await port.dialect?.(row.from_user_id) ?? "eg";
    const body = errandNotice({ status: "unavailable", runner: who, item }, d) ?? ERRAND_WORDS.unavailableStatus;
    await port.notify(row.from_user_id, `${item} مش موجود`, body, [item, who]);
  }
  return errandNotice({ status: "unavailable", runner: who, item }, "eg") ?? ERRAND_WORDS.unavailableStatus;
}

export async function execErrandAltAnswer(
  userId: string, id: string, ok: boolean, port: RequestAnswerPort,
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
  const r = await port.altAnswer?.(id, userId, ok);
  if (!r) return ERRAND_WORDS.reasonText();
  if (!r.ok) return ERRAND_WORDS.reasonText(r.reason);
  if (r.already) return ERRAND_WORDS.alreadyClosed;

  const row = await port.getAny?.(id);
  if (row?.to_user_id) {
    const who = (await port.name(userId)) ?? "حد من العيلة";
    const alt = row.alt_item || row.item_name || row.payload?.message || "البديل";
    if (ok) {
      await port.notify(row.to_user_id, `${who} وافق`, `${ERRAND_WORDS.altAccepted}: ${alt}`, [who, alt], id);
    } else {
      await port.notify(row.to_user_id, "اتلغى", `${who} رفض البديل (${alt})`, [who, alt]);
    }
  }
  return ok ? ERRAND_WORDS.altAccepted : ERRAND_WORDS.unavailableStatus;
}

export async function execErrandDone(
  userId: string,
  input: { id: string; paidFrom: "own" | "house"; amount: number; item: string; qty?: number },
  port: RequestAnswerPort,
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
  const r = await port.done?.(input.id, userId, input.paidFrom, input.amount, input.item, input.qty ?? 1);
  if (!r) return ERRAND_WORDS.reasonText();
  if (!r.ok) return ERRAND_WORDS.reasonText(r.reason);
  if (r.already) return ERRAND_WORDS.alreadyClosed;

  const row = (await port.getAny?.(input.id)) ?? (await port.get(input.id, userId));
  const who = (await port.name(userId)) ?? "حد من العيلة";
  if (r.status === "awaiting_approval") {
    if (row?.family_id) {
      const holders = (await port.approvers?.(row.family_id, input.amount)) ?? [];
      for (const approverId of holders) {
        if (approverId === userId) continue;
        await port.notify(
          approverId,
          "طلب موافقة على فلوس البيت",
          `${ERRAND_WORDS.approveAsk(who, input.amount)} — ${input.item}`,
          [who, input.item],
          input.id,
        );
      }
    }
    return ERRAND_WORDS.awaitApproval;
  }
  if (row?.from_user_id) {
    const d = await port.dialect?.(row.from_user_id) ?? "eg";
    const body = errandNotice({ status: "done", runner: who, item: input.item }, d) ?? `${who} جاب ${input.item}`;
    await port.notify(row.from_user_id, `${who} جابها`, body, [who, input.item]);
  }
  return ERRAND_WORDS.done;
}

export async function execErrandApprove(
  userId: string, id: string, ok: boolean, port: RequestAnswerPort,
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
  // Read before approve(false) clears house_amount.
  const row = await port.getAny?.(id);
  const r = await port.approve?.(id, userId, ok);
  if (!r) return ERRAND_WORDS.reasonText();
  if (!r.ok) return ERRAND_WORDS.reasonText(r.reason);
  if (r.already) return ERRAND_WORDS.alreadyClosed;

  if (row) {
    const runnerName = row.to_user_id ? ((await port.name(row.to_user_id)) ?? "حد من العيلة") : "حد من العيلة";
    const item = row.item_name || row.payload?.message || "الطلب";
    if (ok) {
      if (row.to_user_id && row.to_user_id !== userId) {
        await port.notify(row.to_user_id, "اتوافق على فلوس البيت", `${ERRAND_WORDS.done} — ${item}`, [item]);
      }
      if (row.from_user_id && row.from_user_id !== userId) {
        const d = await port.dialect?.(row.from_user_id) ?? "eg";
        const body = errandNotice({ status: "done", runner: runnerName, item }, d) ?? `${runnerName} جاب ${item}`;
        await port.notify(row.from_user_id, `${runnerName} جابها`, body, [runnerName, item]);
      }
    } else if (row.to_user_id) {
      await port.notify(row.to_user_id, "فلوس البيت اترفضت", `${ERRAND_WORDS.approvalDeclined} — ${item}`, [item], id);
    }
  }
  return ok ? ERRAND_WORDS.done : ERRAND_WORDS.approvalDeclined;
}

/** ضغطة زرار errand على تليجرام: null لو الـdata مش بتاعتنا. الـuserId لازم يجي من الشات المربوط، والملكية بتتشيّك في port.get أو الـRPC. */
export async function answerErrandCallback(data: string, userId: string, port: RequestAnswerPort): Promise<string | null> {
  const cb = parseErrandCallback(data);
  if (!cb) return null;
  switch (cb.action) {
    case "accept":
    case "decline": {
      const r = await execAnswerMemberRequest(userId, cb, port);
      return r.replace(/^(accepted|declined): /, "");
    }
    case "unavailable": {
      if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
      const row = await port.get(cb.id, userId);
      if (!row) return ERRAND_WORDS.notFound;
      if (row.status !== "accepted") return row.status === "done" ? ERRAND_WORDS.alreadyClosed : ERRAND_WORDS.reasonText("not_accepted");
      return ERRAND_WORDS.askAlt; // الضغطة سؤال بس؛ البديل (أو «مفيش») بيوصل في رد تاني على execErrandUnavailable
    }
    case "alt_accept":
    case "alt_refuse":
      return await execErrandAltAnswer(userId, cb.id, cb.ok, port);
    case "approve":
    case "approve_decline":
      return await execErrandApprove(userId, cb.id, cb.ok, port);
    case "bought": {
      if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
      const row = await port.get(cb.id, userId);
      if (!row) return ERRAND_WORDS.notFound;
      if (row.status === "done" || row.status === "awaiting_approval") return ERRAND_WORDS.alreadyClosed;
      if (row.status === "approval_declined") return ERRAND_WORDS.askAmount;
      if (row.status !== "accepted" && row.status !== "alt_accepted") return ERRAND_WORDS.reasonText("not_accepted");
      return ERRAND_WORDS.askPaidFrom;
    }
    case "bought_own":
    case "bought_house": {
      if (!familyMeshEnabled()) return "مرفوض: الرد على طلبات العيلة مش متاح دلوقتي.";
      const row = await port.get(cb.id, userId);
      if (!row) return ERRAND_WORDS.notFound;
      if (row.status === "done" || row.status === "awaiting_approval") return ERRAND_WORDS.alreadyClosed;
      if (
        (row.status !== "accepted" && row.status !== "alt_accepted" && row.status !== "approval_declined") ||
        (row.status === "approval_declined" && cb.action === "bought_house")
      ) {
        return ERRAND_WORDS.reasonText("not_accepted");
      }
      return ERRAND_WORDS.askAmount;
    }
  }
}

const ERRAND_ROW_COLUMNS = "id,status,from_user_id,to_user_id,payload,family_id,subject_person_id,item_name,item_qty,house_amount,alt_item,paid_from";

/** RPC result for the port: an error is logged (the caller sees only the generic text) and becomes null. */
function rpcAnswer(fn: string, data: unknown, error: { message: string } | null): ErrandAnswer | null {
  if (error) console.error(fn, error.message);
  return error ? null : (data as ErrandAnswer);
}

export function supabaseRequestAnswerPort(sb: SupabaseClient): RequestAnswerPort {
  return {
    async get(id, userId) {
      const { data } = await sb.from("zad_agent_handoffs").select(ERRAND_ROW_COLUMNS)
        .eq("id", id).eq("to_user_id", userId).eq("handoff_kind", "errand").maybeSingle();
      return (data as RequestRow | null) ?? null;
    },
    async getAny(id) {
      const { data } = await sb.from("zad_agent_handoffs").select(ERRAND_ROW_COLUMNS)
        .eq("id", id).eq("handoff_kind", "errand").maybeSingle();
      return (data as RequestRow | null) ?? null;
    },
    async answer(id, userId, accept) {
      const { data, error } = await sb.rpc("zad_errand_answer_service", { p_user: userId, p_handoff: id, p_accept: accept });
      return rpcAnswer("zad_errand_answer_service", data, error);
    },
    async unavailable(id, userId, alt) {
      const { data, error } = await sb.rpc("zad_errand_unavailable_service", { p_user: userId, p_handoff: id, p_alt: alt });
      return rpcAnswer("zad_errand_unavailable_service", data, error);
    },
    async altAnswer(id, userId, ok) {
      const { data, error } = await sb.rpc("zad_errand_alt_answer_service", { p_user: userId, p_handoff: id, p_ok: ok });
      return rpcAnswer("zad_errand_alt_answer_service", data, error);
    },
    async done(id, userId, paidFrom, amount, item, qty) {
      const { data, error } = await sb.rpc("zad_errand_done_service", {
        p_user: userId, p_handoff: id, p_paid_from: paidFrom, p_amount: amount, p_item: item, p_qty: qty,
      });
      return rpcAnswer("zad_errand_done_service", data, error);
    },
    async approve(id, userId, ok) {
      const { data, error } = await sb.rpc("zad_errand_approve_service", { p_user: userId, p_handoff: id, p_ok: ok });
      return rpcAnswer("zad_errand_approve_service", data, error);
    },
    async approvers(familyId, amount) {
      const { data, error } = await sb.from("zad_family_responsibilities").select("user_id,max_amount,ends_at")
        .eq("family_id", familyId).eq("domain", "house_money").is("subject_user", null).is("revoked_at", null);
      if (error || !data) return [];
      const now = Date.now();
      return (data as Array<{ user_id: string; max_amount: number | string | null; ends_at: string | null }>)
        .filter((r) => (!r.ends_at || Date.parse(r.ends_at) > now) && (r.max_amount == null || Number(r.max_amount) >= amount))
        .map((r) => r.user_id);
    },
    async name(userId) {
      const { data } = await sb.from("family_members").select("alias").eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      return (data as { alias?: string | null } | null)?.alias ?? null;
    },
    async notify(userId, title, body, typed, errandId) {
      await tellMember(sb, userId, title, body, typed, errandId);
    },
    async dialect(userId) {
      const { data } = await sb.from("zad_users").select("country").eq("id", userId).maybeSingle();
      return String((data as { country?: string | null } | null)?.country ?? "").toUpperCase() === "SA" ? "sa" : "eg";
    },
  };
}

// ── انتهاء مشاوير محدش رد عليها (نفس كرون deliver_handoffs) ─────────────────────────────────────────

export interface OpenErrand { id: string; from_user_id: string; to_user_id: string; status: string; created_at: string; payload: { message?: string; urgent?: boolean } }

export interface ErrandExpiryPort extends Pick<RequestAnswerPort, "name" | "notify" | "dialect"> {
  /** مشاوير pending/delivered اللي عدّى عليها ساعة على الأقل. */
  open(limit: number, olderThanIso: string): Promise<OpenErrand[]>;
  /** zad_errand_expire_service: القفل والتحويل جوّا قاعدة البيانات، والتكرار بيرجع already. */
  expire(id: string): Promise<ErrandAnswer | null>;
}

/** بيقفل المشاوير المنتهية مرة واحدة ويقول للي طلب. التنبيه (nudge) متأجل: مفيش حقل بيسجّل وقته على الصف. */
export async function expireStaleErrands(port: ErrandExpiryPort, nowMs = Date.now()): Promise<{ expired: number }> {
  let expired = 0;
  // ٥٠٠ مش ٥٠: الأقدم الأول، فمشوار عاجل ممكن يستخبى ورا ٥٠ عادي لسه مانتهوش.
  for (const e of await port.open(500, new Date(nowMs - 3_600_000).toISOString())) {
    const alias = await port.name(e.to_user_id);
    // shortcut: nudge مش بيتبعت لأن مفيش حقل nudged على الصف؛ نضيفه ونبعت التنبيه لما الحقل يتعمل.
    const step = expiryStep({ status: e.status, createdIso: e.created_at, urgent: e.payload?.urgent === true, toAlias: alias }, new Date(nowMs).toISOString());
    if (step.kind !== "expire") continue;
    const r = await port.expire(e.id);
    if (!r?.ok || r.already) continue;
    expired++;
    const d = await port.dialect?.(e.from_user_id) ?? "eg";
    const text = r.rerouted_to !== undefined && r.rerouted_to
      ? errandNotice({ status: "expired", runner: alias, item: e.payload?.message ?? null, reroutedTo: r.rerouted_to }, d) ?? step.senderText
      : step.senderText;
    await port.notify(e.from_user_id, `${alias ?? "حد من العيلة"} مارّدش`, text, [e.payload?.message ?? "", alias ?? "", r.rerouted_to || ""]);
  }
  return { expired };
}

export function supabaseErrandExpiryPort(sb: SupabaseClient): ErrandExpiryPort {
  const base = supabaseRequestAnswerPort(sb);
  return {
    name: base.name, notify: base.notify, dialect: base.dialect,
    async open(limit, olderThanIso) {
      const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,status,created_at,payload")
        .eq("handoff_kind", "errand").in("status", ["pending", "delivered"]).lte("created_at", olderThanIso).order("created_at").limit(limit);
      return (data ?? []) as OpenErrand[];
    },
    async expire(id) {
      const { data, error } = await sb.rpc("zad_errand_expire_service", { p_handoff: id });
      return rpcAnswer("zad_errand_expire_service", data, error);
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
