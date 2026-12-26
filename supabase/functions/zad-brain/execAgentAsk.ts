// execAgentAsk.ts — عقل فرد بيسأل عقل فرد تاني: ask_member_agent / answer_member_agent.
// لو B سمح بالمجال (familyScope.can) وفيه معلومات: الإجابة فوراً لـA من اللي سمح بيه، من غير ما نزعج B.
// غير كده: B بيتسأل مرة واحدة، وردّه (نعم/لأ/بعدين) هو اللي بيحدد. fail closed في كل خطوة.
// الصف في zad_agent_handoffs نوع agent_ask؛ السؤال والرد جوه payload (مفيش أعمدة جديدة).

import { appointmentFacts } from "../_shared/appointmentFacts.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { buildMemberAgentHandoff, familyMeshEnabled } from "../_shared/familyAgentMesh.ts";
import { type FamilyScope, loadFamilyScope } from "../_shared/familyScope.ts";
import { type Domain } from "../_shared/or/visibilityMatrix.ts";
import { answerFromScope, type Fact } from "../_shared/agentAsk.ts";
import { askOwnerText, declinedText, relayAnswerText } from "../_shared/agentAskText.ts";
import { parsePermissionReply } from "../_shared/permissionReply.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";
import { supabaseDeliveryPort, supabaseHandoffPort } from "./execMemberHandoff.ts";
import { pushToDevice, pushToTelegram } from "./push.ts";

const DOMAINS: readonly Domain[] = ["tasks", "goals", "spending", "budget_total", "medicines", "inventory", "memory", "schedule"];
const QUESTION_MAX = 300;
/** سؤال محدش رد عليه بعد ٢٤ ساعة بيتقفل. */
export const AGENT_ASK_TTL_MS = 24 * 3_600_000;

export interface AskRow { id: string; status: string; from_user_id: string; family_id: string; created_at: string; payload: { question?: string; domain?: string; answer?: string } }

export interface AgentAskPort {
  household: ReturnType<typeof supabaseHandoffPort>["household"];
  scope(userId: string, familyId: string): Promise<FamilyScope>;
  /** معلومات صاحب المجال (B) بس. الفحص على الإذن بيحصل قبل النداء ده في مسار الإجابة الفورية. */
  facts(ownerId: string, familyId: string, domain: Domain, nowMs: number): Promise<Fact[]>;
  insert(row: Record<string, unknown>): Promise<string | null>;
  get(id: string, userId: string): Promise<AskRow | null>;
  /** تحويل مشروط من delivered: true لو الصف ده بتاعنا (الرد مرة واحدة). */
  settle(id: string, from: string, to: "done" | "declined" | "expired", payload: Record<string, unknown>): Promise<boolean>;
  notify(userId: string, title: string, body: string, typed?: readonly string[]): Promise<void>;
  /** B في ساعات هدوءه دلوقتي؟ */
  quiet(userId: string, nowMs: number): Promise<boolean>;
}

/** حقائق حساسة (صحة، نفسية، دين…) عمرها ما بتتبعت لحد تاني، حتى بموافقة B على الإجابة. */
const safeFacts = (facts: Fact[]) => facts.filter((f) => !sensitiveTopic(f.note));

const domainOf = (v: unknown): Domain | null => DOMAINS.includes(String(v) as Domain) ? String(v) as Domain : null;

export async function execAskMemberAgent(userId: string, input: any, port: AgentAskPort, nowMs = Date.now()): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: سؤال عقل فرد من العيلة مش متاح دلوقتي.";
  const to = typeof input?.to === "string" ? input.to.trim() : "";
  const question = typeof input?.question === "string" ? input.question.trim() : "";
  const domain = domainOf(input?.domain);
  if (!to || !question || !domain) return "مرفوض: الاسم والمجال والسؤال لازم يتحددوا.";
  if (question.length > QUESTION_MAX) return `مرفوض: السؤال أطول من ${QUESTION_MAX} حرف.`;
  const home = await port.household(userId);
  if (!home) return "العميل مش في عيلة على زاد — الأداة دي للعيلات بس.";

  const built = buildMemberAgentHandoff({
    sender: home.sender, members: home.members, targetHint: to, message: question, handoffKind: "agent_ask", domain: "general",
    enableCalmMediation: false, extraPayload: { question, domain },
  });
  if (!built.ok) {
    return built.reason === "ambiguous_target" || built.reason === "no_target"
      ? `${built.reason === "no_target" ? "no_partner" : "ambiguous"}: ${built.messageAr} اسأل العميل ومتخمّنش.`
      : built.messageAr;
  }
  const b = built.target;
  const familyId = home.sender.familyId;
  if (b.familyId !== familyId) return "مرفوض: السؤال لأفراد نفس البيت بس.";
  const scope = await port.scope(userId, familyId);
  const allowed = scope.can(b.userId, domain);
  const sender = scope.members.find((m) => m.id === userId);
  const targetMinor = scope.members.find((m) => m.id === b.userId)?.minor === true;
  // القاصر مايزعجش بالغ بسؤال مش مسموح له: الرفض هنا، من غير ما B يتسأل.
  if (!allowed && sender?.minor && !targetMinor) return "مرفوض: مش من حقك تسأل عن ده. مفيش حد اتسأل.";

  const alias = b.alias ?? to;
  const fromAlias = home.sender.alias ?? "حد من العيلة";
  const ans = answerFromScope({ fromAlias, domain, text: question }, allowed, allowed ? safeFacts(await port.facts(b.userId, familyId, domain, nowMs)) : []);
  if (ans.kind === "answer") {
    const err = await port.insert({ ...built.handoff, status: "done", payload: { ...built.handoff.payload, answer: ans.text }, done_at: new Date(nowMs).toISOString() });
    if (err) return `مقدرتش أسجّل السؤال: ${err}`;
    return `answer: ${alias} سمح بالمجال ده. الإجابة: ${ans.text}. قولها للعميل مع المصدر، وماتزودش من عندك.`;
  }
  // في هدوء B الصف بيفضل pending والكرون (deliverDueHandoffs) هو اللي يوصّله بعد الهدوء؛ غير كده بيتبلّغ فوراً.
  const quiet = await port.quiet(b.userId, nowMs);
  const err = await port.insert(quiet
    ? { ...built.handoff, status: "pending", payload: { ...built.handoff.payload, deliver_at: new Date(nowMs).toISOString() } }
    : { ...built.handoff, status: "delivered", delivered_at: new Date(nowMs).toISOString() });
  if (err) return `مقدرتش أسجّل السؤال: ${err}`;
  if (!quiet) await port.notify(b.userId, `${fromAlias} بيسأل`, askOwnerText(fromAlias, domain, question), [question, fromAlias]);
  return `asked: ${alias} مسموحش لعقلك يرد لوحده (${ans.reason}). سألته أنا، وردّه هيوصلك لما يرد. ماتقولش إنه رد.`;
}

export async function execAnswerMemberAgent(userId: string, input: any, port: AgentAskPort, nowMs = Date.now()): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على أسئلة العيلة مش متاح دلوقتي.";
  const id = typeof input?.handoff_id === "string" ? input.handoff_id.trim() : "";
  const reply = typeof input?.reply === "string" ? input.reply : "";
  if (!id || !reply.trim()) return "مرفوض: رقم السؤال والرد لازم يتحددوا.";
  const row = await port.get(id, userId);
  if (!row) return "مرفوض: مفيش سؤال ليك بالرقم ده.";
  if (row.status !== "delivered") return "السؤال ده اتقفل قبل كده.";
  if (nowMs - Date.parse(row.created_at) > AGENT_ASK_TTL_MS) {
    await port.settle(id, "delivered", "expired", row.payload);
    return "السؤال ده انتهى (عدّى عليه أكتر من يوم).";
  }
  const who = (await port.household(userId))?.sender.alias ?? "حد من العيلة";
  const p = parsePermissionReply(reply);
  if (p === "unclear") return "unclear: مفهمتش، اسأل العميل تاني: يسمح يتردّ على السؤال ده ولا لأ؟";
  if (p === "later") return "later: تمام، السؤال هيفضل مستني.";
  if (p === "deny") {
    if (!await port.settle(id, "delivered", "declined", row.payload)) return "السؤال ده اتقفل قبل كده.";
    await port.notify(row.from_user_id, `${who} ردّ`, declinedText(who), [who]);
    return "declined: قولتله إنك مش عايز تردّ.";
  }
  // allow: B سمح بإجابة واحدة بنفسه، فالمعلومات من عنده هو من غير فحص الإذن العام.
  const domain = domainOf(row.payload.domain) ?? "memory";
  const ans = answerFromScope({ fromAlias: who, domain, text: row.payload.question ?? "" }, true, safeFacts(await port.facts(userId, row.family_id, domain, nowMs)));
  const text = ans.kind === "answer" ? ans.text : "معنديش معلومة عن ده";
  if (!await port.settle(id, "delivered", "done", { ...row.payload, answer: text })) return "السؤال ده اتقفل قبل كده.";
  await port.notify(row.from_user_id, `${who} ردّ`, relayAnswerText(who, text), [text, who]);
  return `done: بعتّ له: ${text}`;
}

export function supabaseAgentAskPort(sb: SupabaseClient): AgentAskPort {
  return {
    household: supabaseHandoffPort(sb).household,
    scope: (userId, familyId) => loadFamilyScope(sb, userId, familyId),
    async facts(ownerId, familyId, domain, nowMs) {
      const iso = new Date(nowMs).toISOString();
      if (domain === "memory") {
        const { data, error } = await sb.from("zad_memory").select("note,last_seen").eq("user_id", ownerId).eq("family_id", familyId)
          .is("superseded_by", null).or(`valid_until.is.null,valid_until.gt.${iso}`).limit(10);
        return error ? [] : ((data ?? []) as Array<{ note: string | null; last_seen: string | null }>).map((r) => ({ note: r.note ?? "", source: "ذاكرته", at: r.last_seen ?? iso }));
      }
      if (domain === "schedule") {
        const { data, error } = await sb.from("zad_appointments").select("title,starts_at").eq("user_id", ownerId).eq("status", "upcoming")
          .gte("starts_at", iso).lte("starts_at", new Date(nowMs + 2 * 86_400_000).toISOString()).order("starts_at").limit(10);
        return error ? [] : appointmentFacts(((data ?? []) as Array<{ title: string | null; starts_at: string }>).map((r) => ({ title: r.title ?? "ميعاد", starts_at: r.starts_at, status: "upcoming" })), nowMs);
      }
      return []; // shortcut: مصدر المعلومات لمجالين بس (memory/schedule)؛ الباقي بيسأل B لحد ما نضيف قارئ لكل مجال.
    },
    async insert(row) {
      const { error } = await sb.from("zad_agent_handoffs").insert(row);
      return error ? error.message : null;
    },
    async get(id, userId) {
      const { data } = await sb.from("zad_agent_handoffs").select("id,status,from_user_id,family_id,created_at,payload")
        .eq("id", id).eq("to_user_id", userId).eq("handoff_kind", "agent_ask").maybeSingle();
      return (data as AskRow | null) ?? null;
    },
    async settle(id, from, to, payload) {
      const { data } = await sb.from("zad_agent_handoffs").update({ status: to, payload, done_at: new Date().toISOString() }).eq("id", id).eq("status", from).select("id");
      return (data ?? []).length === 1;
    },
    async quiet(userId, nowMs) { return (await supabaseDeliveryPort(sb).recipientClock(userId)).quiet(nowMs); },
    async notify(userId, title, body, typed) {
      await pushToDevice(sb, userId, title, body, undefined, false, { critical: false }, undefined, typed).catch(() => {});
      await pushToTelegram(userId, title, body, undefined, undefined, false, undefined, undefined, undefined, undefined, undefined, undefined, undefined, undefined, false, undefined, typed).catch(() => {});
    },
  };
}

/** أسئلة اتبعتت للعميل وهو لسه ماردش، للـsnapshot. */
export async function pendingAgentAsks(sb: SupabaseClient, userId: string, names: Map<string, string>, nowMs = Date.now()) {
  if (!familyMeshEnabled()) return [];
  const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,created_at,payload")
    .eq("to_user_id", userId).eq("handoff_kind", "agent_ask").eq("status", "delivered").order("created_at").limit(3);
  return ((data ?? []) as Array<{ id: string; from_user_id: string; created_at: string; payload: { question?: string; domain?: string } }>)
    .filter((r) => nowMs - Date.parse(r.created_at) <= AGENT_ASK_TTL_MS)
    .map((r) => ({
      id: r.id, from: names.get(r.from_user_id) ?? "فرد من العيلة", domain: r.payload.domain, question: r.payload.question ?? "",
      ask: "فرد من العيلة بيسأل عن حاجة تخص العميل: اسأله يسمح ترد ولا لأ، وبعد جوابه الصريح نادي answer_member_agent بالـhandoff_id وكلامه في reply.",
    }));
}
