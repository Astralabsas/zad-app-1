// kinAsk.ts — «ابعت لبابا يوافق» من أي حساب: لو «بابا» مش معروف زاد بتسأل مرة بأسامي الكبار في البيت،
// وبعد الجواب بتحفظ الصلة وتنفّذ الطلب اللي كان مستني (آخر رسالة للعميل في المحادثة، من غير تخزين جديد).
// طلب الشرا = رسالة PURCHASE_REQUEST في شات العيلة، نفس صف التطبيق؛ الموافقة والرفض زي ما هما.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { normalizeAr } from "../_shared/amazonNeeds.ts";
import { isMinorMeshMember } from "../_shared/familyAgentMesh.ts";
import { type FamilyPartner, resolvePartner } from "../_shared/familyRelay.ts";
import type { DialectCode } from "../_shared/dialect.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { kinRelation } from "../_shared/kinship.ts";
import { relayFailureReply, supabaseRelayPort } from "./execFamilyRelay.ts";
import { execSetFamilyRelation } from "./execKinship.ts";
import { supabaseHandoffPort } from "./execMemberHandoff.ts";
import { normalizeDigits, parseRelay } from "./fastPath.ts";
import type { SharedTurn } from "./sharedConversation.ts";

export interface KinHome {
  familyId: string;
  memberId: string;
  admin: boolean;
  speakerRole: string | null;
  partners: FamilyPartner[];
  /** الكبار في بيت المتكلم بس. */
  adults: ReadonlySet<string>;
  admins: ReadonlySet<string>;
}

export interface KinPort {
  home(): Promise<KinHome | null>;
  dialect(): Promise<DialectCode>;
  history(): Promise<SharedTurn[]>;
  saveRelation(member: string, relation: string): Promise<string>;
  /** نفس الطلب لسه مستني = مانكررهوش. */
  pending(familyId: string, memberId: string, message: string): Promise<boolean>;
  request(row: { family_id: string; sender_id: string; message: string; message_type: "PURCHASE_REQUEST"; metadata: string }): Promise<string | null>;
  relay(to: string, text: string): Promise<string>;
}

export interface KinAnswer {
  reply: string;
  executed: Array<{ tool: string; ok: boolean; summary: string }>;
}

type Order =
  | { kind: "purchase"; to: string; item: string; amount: number }
  | { kind: "relay"; to: string; text: string };

const BUY = /(?:^|\s)(?:[أا]شتري|[أا]جيب)\s+(.{1,60}?)\s+(?:بحوالي\s+|ب\s?ـ?\s?)(\d+(?:\.\d+)?)/;
const ASK_WHOM = /(?:^|\s)(?:ابعت|ابعتي|قول|قولي|[أا]ست[أا]ذن|[أا]س[أا]ل|كلم|خلي)\s+(\S+)/;
const APPROVE = /يوافق|توافق|موافق|[أا]ست[أا]ذن/;
const YES = /^(?:اه|ايوه|ايوا|نعم|اي|صح|هو|هي)$/;

export function parseOrder(message: string): Order | null {
  const text = normalizeDigits(message).replace(/\s+/g, " ").trim();
  const buy = BUY.exec(text), whom = ASK_WHOM.exec(text)?.[1].replace(/[.،!؟?]+$/, "");
  if (buy && whom && APPROVE.test(text) && Number(buy[2]) > 0) {
    // «لبابا» ⇒ «بابا»، «للوالد» ⇒ «الوالد».
    const to = kinRelation(whom) ? whom : whom.startsWith("لل") ? `ال${whom.slice(2)}` : whom.replace(/^ل/, "");
    return { kind: "purchase", to, item: buy[1], amount: Number(buy[2]) };
  }
  const relay = parseRelay(text.replace(/[.!]+$/, ""));
  return relay?.kind === "relay" ? { kind: "relay", to: relay.to, text: relay.text } : null;
}

const nameOf = (p: FamilyPartner) => [p.alias, ...(p.aliases ?? [])].map((n) => (n ?? "").trim()).find((n) => n && n !== "فرد من العيلة") ?? "";
const namesOf = (p: FamilyPartner) => [p.alias, ...(p.aliases ?? [])].map((n) => normalizeAr(n ?? "")).filter(Boolean);

const FEMALE = new Set(["mother", "sister", "daughter", "wife", "grandmother", "granddaughter", "aunt"]);
const MALE = new Set(["father", "brother", "son", "husband", "grandfather", "grandson", "uncle"]);
const otherGender = (a: string, b: string) => (FEMALE.has(a) && MALE.has(b)) || (MALE.has(a) && FEMALE.has(b));

/** «ماما نادية» اسمها بيقول إنها مش «بابا». */
const namedOtherwise = (p: FamilyPartner, relation: string) =>
  namesOf(p).some((n) => (kinRelation(n.split(" ")[0]) ?? relation) !== relation);

/** المرشحين: كبار البيت اللي مفيش حاجة معروفة بتقول إنهم مش الصلة دي، وأدمن العيلة الأول. */
function candidates(home: KinHome, word: string): FamilyPartner[] {
  const relation = kinRelation(word);
  return home.partners.filter((p) =>
    home.adults.has(p.userId) && nameOf(p) && (!p.relation || p.relation === relation) &&
    !(relation && (namedOtherwise(p, relation) || otherGender(p.householdRole ?? "", relation)))
  ).sort((a, b) => Number(home.admins.has(b.userId)) - Number(home.admins.has(a.userId)));
}

function question(word: string, people: FamilyPartner[]): string {
  return people.length === 1
    ? `${word} هو ${nameOf(people[0])}؟ (آه ولا لأ)`
    : `${word} يبقى مين: ${people.map(nameOf).join(" ولا ")}؟`;
}

/** true = «بابا» مش معروف ولازم نسأل. */
function unknownKin(home: KinHome, word: string): boolean {
  if (!kinRelation(word)) return false;
  const found = resolvePartner(home.partners, word, home.speakerRole);
  return found.kind === "none" && candidates(home, word).length > 0;
}

async function carryOut(port: KinPort, home: KinHome, order: Order, target: FamilyPartner): Promise<KinAnswer | null> {
  const name = nameOf(target);
  if (order.kind === "relay") {
    const result = await port.relay(name, order.text);
    if (!result.startsWith("sent")) {
      const reply = relayFailureReply(result);
      return reply ? { reply, executed: [] } : null;
    }
    return { reply: `وصّلت الرسالة لـ${name}: «${order.text}»`, executed: [{ tool: "relay_to_partner", ok: true, summary: `اتبعتت الرسالة لـ${name}` }] };
  }
  // الأدمن هو اللي بيوافق؛ مفيش أدمن غير المتكلم = مفيش حد يتبعتله طلب.
  const approvers = home.admins.has(target.userId)
    ? name
    : home.partners.filter((p) => home.admins.has(p.userId)).map(nameOf).filter(Boolean).join(" أو ");
  if (home.admin || !approvers) return null;
  const message = `عايز أشتري ${order.item} بـ${order.amount}`;
  const waiting = `طلبك «${order.item}» بـ${order.amount} وصل لـ${approvers}، ومستني الموافقة.`;
  if (await port.pending(home.familyId, home.memberId, message)) return { reply: waiting, executed: [] };
  const error = await port.request({
    family_id: home.familyId, sender_id: home.memberId, message, message_type: "PURCHASE_REQUEST",
    metadata: JSON.stringify({ amount: order.amount, status: "PENDING", kind: "purchase" }),
  });
  if (error) return { reply: "ماقدرتش أبعت الطلب دلوقتي، جرّب تاني.", executed: [] };
  return { reply: waiting, executed: [{ tool: "purchase_request", ok: true, summary: `طلب شرا «${order.item}» بـ${order.amount} مستني الموافقة` }] };
}

/** null = الرسالة مش لينا، والمسار العادي ياخدها. */
export async function answerKin(message: string, port: KinPort): Promise<KinAnswer | null> {
  const said = message.replace(/[.،!؟?\s]+$/, "").trim();
  const order = parseOrder(message);
  if (order) {
    const home = await port.home();
    if (!home) return null;
    if (unknownKin(home, order.to)) {
      const dialect = await port.dialect(), people = candidates(home, order.to);
      return { reply: inDialect(question(order.to, people), dialect, people.map(nameOf)), executed: [] };
    }
    // رسالة لحد معروف ليها مسارها؛ طلب الشرا بس هو اللي بنكمله هنا.
    const found = resolvePartner(home.partners, order.to, home.speakerRole);
    if (order.kind !== "purchase" || found.kind !== "ok") return null;
    return say(port, await carryOut(port, home, order, found.partner), [order.item, ...home.partners.map(nameOf)]);
  }

  // جواب على سؤالنا: آخر لفتين = الطلب ثم سؤال زاد.
  if (!said || said.split(/\s+/).length > 3) return null;
  const turns = await port.history();
  const asked = turns.at(-1), before = turns.at(-2);
  if (asked?.role !== "assistant" || before?.role !== "user") return null;
  const waiting = parseOrder(before.text);
  if (!waiting || !kinRelation(waiting.to)) return null;
  const home = await port.home();
  if (!home) return null;
  const people = candidates(home, waiting.to);
  if (!people.length) return null;
  const names = people.map(nameOf), dialect = await port.dialect();
  const q = question(waiting.to, people);
  if (asked.text.trim() !== q && asked.text.trim() !== inDialect(q, dialect, names)) return null;
  const answer = normalizeAr(said).replace(/^(?:هو|هي|ده|دي) /, "");
  const named = people.filter((p) => namesOf(p).includes(answer));
  const target = named.length === 1 ? named[0] : people.length === 1 && YES.test(answer) ? people[0] : null;
  if (!target) return null;
  const saved = await port.saveRelation(nameOf(target), kinRelation(waiting.to)!);
  if (!saved.startsWith("saved")) return null;
  return say(port, await carryOut(port, home, waiting, target), [waiting.kind === "purchase" ? waiting.item : waiting.text, ...names]);
}

async function say(port: KinPort, answer: KinAnswer | null, keep: string[]): Promise<KinAnswer | null> {
  return answer && { ...answer, reply: inDialect(answer.reply, await port.dialect(), keep) };
}

export function supabaseKinPort(
  sb: SupabaseClient, userId: string,
  deps: { dialect: () => Promise<DialectCode>; history: () => Promise<SharedTurn[]>; relay: KinPort["relay"] },
): KinPort {
  const relayPort = supabaseRelayPort(sb);
  let home: Promise<KinHome | null> | null = null;
  const load = async (): Promise<KinHome | null> => {
    const [mine, me] = await Promise.all([supabaseHandoffPort(sb).household(userId), relayPort.sender(userId)]);
    if (!mine || !me) return null;
    const [partners, speakerRole, ids] = await Promise.all([
      relayPort.partners(userId), relayPort.speakerRole!(userId), relayPort.homeMemberIds(me.familyId),
    ]);
    const sameHome = new Set(ids);
    const here = partners.filter((p) => sameHome.has(p.memberId));
    const children = new Set(mine.members.filter((m) => m.memberKind === "child" || isMinorMeshMember(m)).map((m) => m.userId));
    return {
      familyId: me.familyId, memberId: me.memberId, admin: mine.sender.role === "admin", speakerRole, partners: here,
      adults: new Set(here.filter((p) => !children.has(p.userId)).map((p) => p.userId)),
      admins: new Set(here.filter((p) => p.role === "admin").map((p) => p.userId)),
    };
  };
  return {
    ...deps,
    home: () => home ??= load(),
    saveRelation: (member, relation) => execSetFamilyRelation(sb, userId, { member, relation }),
    async pending(familyId, memberId, message) {
      const { data } = await sb.from("chat_messages").select("metadata")
        .eq("family_id", familyId).eq("sender_id", memberId).eq("message_type", "PURCHASE_REQUEST").eq("message", message)
        .gte("created_at", new Date(Date.now() - 24 * 3600_000).toISOString()).limit(5);
      return ((data ?? []) as Array<{ metadata: string | null }>).some((r) => String(r.metadata).includes("PENDING"));
    },
    async request(row) {
      const { error } = await sb.from("chat_messages").insert(row);
      return error?.message ?? null;
    },
  };
}
