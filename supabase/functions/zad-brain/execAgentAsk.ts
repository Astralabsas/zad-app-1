// execAgentAsk.ts — عقل فرد بيسأل عقل فرد تاني: ask_member_agent / answer_member_agent.
// لو B سمح بالمجال (familyScope.can) وفيه معلومات: الإجابة فوراً لـA من اللي سمح بيه، من غير ما نزعج B.
// غير كده: B بيتسأل مرة واحدة، وردّه (نعم/لأ/بعدين) هو اللي بيحدد. fail closed في كل خطوة.
// الصف في zad_agent_handoffs نوع agent_ask؛ السؤال والرد جوه payload (مفيش أعمدة جديدة).
// payload.free = سؤال وصل للفرد نفسه («اسأل هالة…»، familyQuestionTurn.ts): بيرد بكلامه هو خلال ٤٨ ساعة، وكلامه بيرجع للي سأل بس.

import { appointmentFacts } from "../_shared/appointmentFacts.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { buildMemberAgentHandoff, familyMeshEnabled } from "../_shared/familyAgentMesh.ts";
import { type FamilyScope, loadFamilyScope } from "../_shared/familyScope.ts";
import { type Domain } from "../_shared/or/visibilityMatrix.ts";
import { answerFromScope, type Fact } from "../_shared/agentAsk.ts";
import { askOwnerText, declinedText, relayAnswerText } from "../_shared/agentAskText.ts";
import { parsePermissionReply } from "../_shared/permissionReply.ts";
import { partsOf, type WorkNote } from "./familyWork.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";
import { supabaseDeliveryPort, supabaseHandoffPort } from "./execMemberHandoff.ts";
import { isSurprise, type RelayPort } from "./execFamilyRelay.ts";
import type { AgreedTask } from "./dayChange.ts";
import { about, agree, answerNews, changedNews, GENERIC_HEAD, ordersIt, plain, PRIVATE, sameMatter, shareable } from "./familyQuestion.ts";
import { tellMember } from "./push.ts";

const DOMAINS: readonly Domain[] = ["tasks", "goals", "spending", "budget_total", "medicines", "inventory", "memory", "schedule"];
const QUESTION_MAX = 300;
/** سؤال محدش رد عليه بعد ٢٤ ساعة بيتقفل. */
export const AGENT_ASK_TTL_MS = 24 * 3_600_000;
/** والسؤال الحر بيستنى يومين. */
export const FREE_ASK_TTL_MS = 48 * 3_600_000;
export const askTtlMs = (payload?: { free?: boolean } | null) => payload?.free ? FREE_ASK_TTL_MS : AGENT_ASK_TTL_MS;

export interface AskRow {
  id: string; status: string; from_user_id: string; to_user_id?: string; family_id: string; created_at: string; done_at?: string | null;
  /** RLS: الاتنين يقدروا يقروا الصف، فـanswer هو الكلام اللي ينفع يوصل بس. */
  payload: {
    question?: string; domain?: string; answer?: string; free?: boolean; from_alias?: string; to_alias?: string;
    /** The asker's appointment it is about, as it stood when asked: a yes to it is an agreement (dayChange.ts). */
    day?: string; tasks?: AgreedTask[];
    /** What was said about it since, by whoever did some of it (familyWork.ts). */
    notes?: WorkNote[];
    /** Proposed move to a shared outing awaiting the owner's yes (outingChange.ts). */
    move?: { appointment_id: string; starts_at: string; title?: string; place_label?: string | null };
  };
}

export interface AgentAskPort {
  household: ReturnType<typeof supabaseHandoffPort>["household"];
  scope(userId: string, familyId: string): Promise<FamilyScope>;
  /** معلومات صاحب المجال (B) بس. الفحص على الإذن بيحصل قبل النداء ده في مسار الإجابة الفورية. */
  facts(ownerId: string, familyId: string, domain: Domain, nowMs: number): Promise<Fact[]>;
  insert(row: Record<string, unknown>): Promise<string | null>;
  get(id: string, userId: string): Promise<AskRow | null>;
  /** تحويل مشروط من delivered: true لو الصف ده بتاعنا (الرد مرة واحدة). «delivered» = part of it is done and the rest still waits. */
  settle(id: string, from: string, to: "done" | "declined" | "expired" | "delivered", payload: Record<string, unknown>): Promise<boolean>;
  notify(userId: string, title: string, body: string, typed?: readonly string[]): Promise<void>;
  /** B في ساعات هدوءه دلوقتي؟ */
  quiet(userId: string, nowMs: number): Promise<boolean>;
  /** The free questions of the last two days this person sent or got, waiting and answered, newest first. One read. */
  freeRows(side: "from_user_id" | "to_user_id" | "family_id", id: string, nowMs: number): Promise<AskRow[]>;
  /** The asker's own appointments of the coming week. */
  coming?(userId: string, nowMs: number): Promise<ComingAppt[]>;
}

export interface ComingAppt { id: string; title: string | null; kind: string | null; starts_at: string }

const INFO_Q = /(?:^|\s)(?:امتي|متي|فين|وين|ليه|ليش|ازاي|كيف|كام|كم|بكام|ايه|وش|ايش|شنو|شو|when|where|what|why|how|which|who|ne|neden|niye|nerede|nereye|nasil|nasıl|kac|kaç|kacta|kaçta|kim|hangi)(?=\s|$)/;
const EN_TR_ASK = /(?:^|\s)(?:can|could|will|would)\s+you(?=\s|$)|(?:abilir|ebilir)\s+misin(?:iz)?(?=\s|$)/;
const EN_STOP = /^(?:the|for|and|with|from|into|onto|about|this|that|your|our|her|his|its|you|can|could|will|would|are|was|were|did|does|have|has|had|not|out|off|all|any|some|one|two)$/;
const EN_TR_GENERIC = /^(?:doctor|appointment|meeting|visit|doktor|randevu|toplanti|toplantı)$/;
const BARE_KIN = /^(?:ماما|امي|والدتي|بابا|ابويا|ابوي|والدي|تيتا|تيته|جدتي|جدو|جدي|ابني|بنتي|ولدي|اختي|اخويا|اخوي|مراتي|زوجتي|جوزي|زوجي|mom|mum|mother|dad|father|sister|brother|wife|husband|son|daughter|anne|annem|baba|babam)$/;
const WEEKDAY: ReadonlyArray<[number, RegExp]> = [
  [0, /(?:^|\s)(?:يوم (?:ال)?(?:حد|احد)|ال(?:حد|احد)|sunday|pazar)(?=\s|$)/],
  [1, /(?:^|\s)(?:(?:ال)?(?:اتنين|اثنين)|monday|pazartesi)(?=\s|$)/],
  [2, /(?:^|\s)(?:(?:ال)?(?:تلات|تلاتا|ثلاثا)|tuesday|sali|salı)(?=\s|$)/],
  [3, /(?:^|\s)(?:يوم (?:ال)?اربع|(?:ال)?اربعا|الاربع|wednesday|carsamba|çarşamba)(?=\s|$)/],
  [4, /(?:^|\s)(?:(?:ال)?خميس|thursday|persembe|perşembe)(?=\s|$)/],
  [5, /(?:^|\s)(?:(?:ال)?جمعه|friday|cuma)(?=\s|$)/],
  [6, /(?:^|\s)(?:(?:ال)?سبت|saturday|cumartesi)(?=\s|$)/],
];
const DAY_INDEX: Record<string, number> = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };

/** Significant words of an appointment title, shared by matterOf and agreedParts. */
export const titleWords = (title: string): string[] => about(title).filter((w) => !EN_STOP.test(w));

function fitsDay(p: string, at: number, nowMs?: number, timeZone = "Africa/Cairo"): boolean {
  const wds = WEEKDAY.filter(([, re]) => re.test(p)).map(([d]) => d);
  if (wds.length && !wds.includes(DAY_INDEX[new Date(at).toLocaleDateString("en-US", { timeZone, weekday: "short" })])) return false;
  if (nowMs !== undefined) {
    const off = /(?:^|\s)(?:بعد (?:بكره|بكرا|باجر|باكر)|day after tomorrow|obur gun|öbür gün)(?=\s|$)/.test(p) ? 2
      : /(?:^|\s)(?:النهارده|اليوم|today|bugun|bugün)(?=\s|$)/.test(p) ? 0
      : /(?:^|\s)(?:بكره|بكرا|باجر|باكر|غدا|tomorrow|yarin|yarın)(?=\s|$)/.test(p) ? 1 : null;
    if (off !== null) {
      const today = new Date(nowMs).toLocaleDateString("en-CA", { timeZone });
      const target = new Date(Date.parse(`${today}T12:00:00Z`) + off * 86_400_000).toISOString().slice(0, 10);
      if (new Date(at).toLocaleDateString("en-CA", { timeZone }) !== target) return false;
    }
  }
  return true;
}

/** «تقدر تودي ماما للدكتور؟» is about «دكتور ماما»: every word of the title is in the question, and no other appointment fits. */
export function matterOf(
  question: string, coming: readonly ComingAppt[], opts?: { nowMs?: number; timeZone?: string },
): { day: string; tasks: AgreedTask[] } | null {
  const p = plain(question);
  if (INFO_Q.test(p) || PRIVATE.test(p)) return null; // «امتى الدكتور؟» asks nobody to do it
  if (!partsOf(question).some((part) => part.verbs.length > 0) && !EN_TR_ASK.test(p)) return null;
  const q = about(question);
  const fits = coming.filter((a) => {
    if (a.kind === "private" || typeof a.title !== "string" || PRIVATE.test(plain(a.title)) || isSurprise(a.title)) return false;
    const at = Date.parse(a.starts_at);
    if (!Number.isFinite(at) || !fitsDay(p, at, opts?.nowMs, opts?.timeZone)) return false;
    const words = titleWords(a.title);
    return words.length > 0 && !(words.length === 1 && BARE_KIN.test(words[0])) && words.some((w) => !GENERIC_HEAD.test(w) && !EN_TR_GENERIC.test(w)) && words.every((w) => q.some((x) => agree(w, x)));
  });
  if (fits.length !== 1) return null;
  const [{ id, title, starts_at }] = fits, at = Date.parse(starts_at);
  // An hour, as busyAt counts it. The one asked can read this row, and every word of the title was just said to them.
  const task = { id, title: title!, start: new Date(at).toISOString(), end: new Date(at + 3_600_000).toISOString() };
  return { day: task.start.slice(0, 10), tasks: [task] };
}

/**
 * A question that was just relayed stays open until they answer. A child's question to an adult is a message and no more: the rule
 * of execAskMemberAgent below.
 */
export function freeAskTracker(port: Pick<AgentAskPort, "scope" | "insert" | "coming">, now: () => number = Date.now): NonNullable<RelayPort["track"]> {
  let scope: Promise<FamilyScope> | null = null, coming: Promise<ComingAppt[]> | undefined; // one load for all the people of one question
  return async ({ fromUserId, fromAlias, familyId, to, text }) => {
    const members = (await (scope ??= port.scope(fromUserId, familyId))).members;
    const from = members.find((m) => m.id === fromUserId), target = members.find((m) => m.id === to.userId);
    if (!from || !target || (from.minor && !target.minor)) return false;
    // A failed read only costs the link: the question itself still goes.
    const nowMs = now();
    const matter = matterOf(text, await (coming ??= port.coming?.(fromUserId, nowMs).catch(() => [])) ?? [], { nowMs });
    const payload = { free: true, question: text, message: text, domain: "general", from_alias: fromAlias, to_alias: to.alias ?? to.label ?? null, ...matter };
    return await port.insert({
      family_id: familyId, from_user_id: fromUserId, to_user_id: to.userId, handoff_kind: "agent_ask", payload,
      status: "delivered", delivered_at: new Date(now()).toISOString(),
    }) === null;
  };
}

/** [told] = they ordered their words said; [names] = who is at home, so «خلي مريم تستناه» goes on. */
export interface Allowed { told?: boolean; names?: readonly string[] }

/**
 * The relative's own words go to the one who asked, and to nobody else. One answer settles the same matter asked twice.
 * «closed» = someone settled it first; «unclear» = a private answer with no yes or no in it, so nothing can be passed on.
 */
export async function passAnswerOn(
  row: AskRow, userId: string, words: string, port: Pick<AgentAskPort, "settle" | "notify" | "freeRows">, nowMs = Date.now(), may: Allowed = {},
): Promise<{ passed: string; kept: boolean } | "closed" | "unclear"> {
  const { text, kept } = shareable(words, { ...may, question: row.payload.question });
  if (!text) return "unclear";
  if (!await port.settle(row.id, "delivered", "done", { ...row.payload, answer: text })) return "closed";
  const question = row.payload.question ?? "";
  for (const r of await port.freeRows("to_user_id", userId, nowMs)) {
    if (r.id === row.id || r.status !== "delivered" || r.from_user_id !== row.from_user_id || !sameMatter(r.payload.question ?? "", question)) continue;
    await port.settle(r.id, "delivered", "done", { ...r.payload, answer: text });
  }
  const news = answerNews({ ...row, payload: { ...row.payload, answer: text } }, await port.freeRows("from_user_id", row.from_user_id, nowMs));
  await port.notify(row.from_user_id, news.title, news.body, news.typed);
  return { passed: text, kept };
}

/** They said yes and now cannot, or the other way: the row holds what is true now, and the asker hears it. */
export async function changeAnswer(
  row: AskRow, words: string, port: Pick<AgentAskPort, "settle" | "notify">, may: Allowed = {},
): Promise<{ passed: string; kept: boolean } | null> {
  const { text, kept } = shareable(words, { ...may, question: row.payload.question });
  if (!text || !await port.settle(row.id, "done", "done", { ...row.payload, answer: text })) return null;
  const news = changedNews(row, text);
  await port.notify(row.from_user_id, news.title, news.body, news.typed);
  return { passed: text, kept };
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

/** [said] = رسالة العميل نفسها: السؤال الحر بيوصله كلامه بالحرف، مش صياغة الموديل. */
export async function execAnswerMemberAgent(userId: string, input: any, port: AgentAskPort, nowMs = Date.now(), said?: string): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: الرد على أسئلة العيلة مش متاح دلوقتي.";
  const id = typeof input?.handoff_id === "string" ? input.handoff_id.trim() : "";
  const reply = typeof input?.reply === "string" ? input.reply : "";
  if (!id || !reply.trim()) return "مرفوض: رقم السؤال والرد لازم يتحددوا.";
  const row = await port.get(id, userId);
  if (!row) return "مرفوض: مفيش سؤال ليك بالرقم ده.";
  if (row.status !== "delivered") return "السؤال ده اتقفل قبل كده.";
  if (nowMs - Date.parse(row.created_at) > askTtlMs(row.payload)) {
    await port.settle(id, "delivered", "expired", row.payload);
    return `السؤال ده انتهى (عدّى عليه أكتر من ${row.payload.free ? "يومين" : "يوم"}).`;
  }
  if (row.payload.free) {
    if (said !== undefined && !` ${plain(said)} `.includes(` ${plain(reply)} `)) {
      return "unclear: حط في reply كلام العميل نفسه بالحرف، الجزء اللي بيرد على السؤال بس.";
    }
    const r = await passAnswerOn(row, userId, reply, port, nowMs, {
      told: said !== undefined && ordersIt(said, row), names: (await port.household(userId))?.members.map((m) => m.alias ?? ""),
    });
    if (r === "closed") return "السؤال ده اتقفل قبل كده.";
    if (r === "unclear") return "unclear: الكلام فيه حاجة خاصة ومفيهوش آه ولا لأ. اسأل العميل: أقول آه ولا لأ؟ والسبب مش هيتقال.";
    return `done: وصّلت رد العميل لـ${row.payload.from_alias ?? "اللي سأل"}: «${r.passed}».${r.kept ? " السبب الخاص ماتقالش، وقول للعميل كده." : ""}`;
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
        const { data, error } = await sb.from("zad_appointments").select("title,kind,starts_at").eq("user_id", ownerId).eq("status", "upcoming")
          .gte("starts_at", iso).lte("starts_at", new Date(nowMs + 2 * 86_400_000).toISOString()).order("starts_at").limit(10);
        return error ? [] : appointmentFacts(((data ?? []) as Array<{ title: string | null; kind?: string | null; starts_at: string }>).map((r) => ({ title: r.title ?? "ميعاد", starts_at: r.starts_at, status: "upcoming", private: r.kind === "private" || isSurprise(r.title ?? "") })), nowMs);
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
      const { data } = await sb.from("zad_agent_handoffs").update({ status: to, payload, ...(to === "delivered" ? {} : { done_at: new Date().toISOString() }) }).eq("id", id).eq("status", from).select("id");
      return (data ?? []).length === 1;
    },
    async quiet(userId, nowMs) { return (await supabaseDeliveryPort(sb).recipientClock(userId)).quiet(nowMs); },
    async freeRows(side, id, nowMs) {
      if (!familyMeshEnabled()) return [];
      const { data } = await sb.from("zad_agent_handoffs").select("id,status,from_user_id,to_user_id,family_id,created_at,done_at,payload")
        .eq(side, id).eq("handoff_kind", "agent_ask").in("status", ["delivered", "done"])
        .gte("created_at", new Date(nowMs - 2 * FREE_ASK_TTL_MS).toISOString()).order("created_at", { ascending: false }).limit(40);
      return ((data ?? []) as AskRow[]).filter((r) =>
        r.payload?.free === true && nowMs - Date.parse(r.status === "done" ? r.done_at ?? r.created_at : r.created_at) <= FREE_ASK_TTL_MS
      );
    },
    async coming(userId, nowMs) {
      const { data } = await sb.from("zad_appointments").select("id,title,kind,starts_at").eq("user_id", userId).eq("status", "upcoming")
        .gte("starts_at", new Date(nowMs).toISOString()).lte("starts_at", new Date(nowMs + 7 * 86_400_000).toISOString()).limit(50);
      return (data ?? []) as ComingAppt[];
    },
    async notify(userId, title, body, typed) {
      await tellMember(sb, userId, title, body, typed);
    },
  };
}

/** أسئلة اتبعتت للعميل وهو لسه ماردش، للـsnapshot. */
export async function pendingAgentAsks(sb: SupabaseClient, userId: string, names: Map<string, string>, nowMs = Date.now()) {
  if (!familyMeshEnabled()) return [];
  // Newest first: a question nobody answered is never closed, and three old ones hid every new one.
  const { data } = await sb.from("zad_agent_handoffs").select("id,from_user_id,created_at,payload")
    .eq("to_user_id", userId).eq("handoff_kind", "agent_ask").eq("status", "delivered").order("created_at", { ascending: false }).limit(3);
  return ((data ?? []) as Array<{ id: string; from_user_id: string; created_at: string; payload: { question?: string; domain?: string; free?: boolean } }>)
    .filter((r) => nowMs - Date.parse(r.created_at) <= askTtlMs(r.payload)).reverse()
    .map((r) => ({
      id: r.id, from: names.get(r.from_user_id) ?? "فرد من العيلة", domain: r.payload.domain, question: r.payload.question ?? "",
      ask: r.payload.free
        ? "السؤال وصل للعميل ومستني رده هو. لو رسالته بترد عليه نادي answer_member_agent بالـhandoff_id وكلامه بالحرف في reply. رسالة عن حاجة تانية مش رد."
        : "فرد من العيلة بيسأل عن حاجة تخص العميل: اسأله يسمح ترد ولا لأ، وبعد جوابه الصريح نادي answer_member_agent بالـhandoff_id وكلامه في reply.",
    }));
}
