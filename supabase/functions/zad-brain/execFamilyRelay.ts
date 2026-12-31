// execFamilyRelay.ts — أداتين العقل لشريك العيلة (E24.1b، docs/agent/E24_PHASE1_SPEC.md):
//   relay_to_partner { to, text }   ⇒ رسالة في شات العيلة (+ تليجرام الشريك لو متربط). كلام جارح ⇒ calmer: اقتراح
//     صيغة أهدى من غير إرسال، وصاحب الرسالة يختار (as_is = يبعت كلامه زي ما هو). ورا ZAD_FAMILY_MESH.
//   ask_partner_pantry { to, item } ⇒ available | missing | not_allowed (موافقة 'pantry' من الشريك).
// السيرفر هو الباب الوحيد: التطبيق والبوت بيوصلوا هنا من agent_turn. القرار في _shared/familyRelay.ts (خالص).
// الـI/O ورا RelayPort عشان التست يشتغل من غير قاعدة بيانات.

import { isCustomerChatId } from "../_shared/telegramChat.ts";
import { loadRelations } from "../_shared/familyMembers.ts";
import { type FamilyScope, loadFamilyScope } from "../_shared/familyScope.ts";
import { tokenlessFetch } from "../_shared/tokenlessFetch.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import {
  decideRelay, type FamilyPartner, isQuestion, type PantryRow, pantryAnswer, type PartnerResolution, RELAY_DAILY_CAP, resolvePartner, toSeveral,
} from "../_shared/familyRelay.ts";
import { familyMeshEnabled, suggestCalmMediation } from "../_shared/familyAgentMesh.ts";
import { MODEL_ONLY } from "./receipts.ts";

export const RELAY_TEXT_MAX = 500;
/** What a sent question ends with when it stays open until they answer. */
export const ASK_OPEN = `${MODEL_ONLY}السؤال مستني رده، وأول ما يرد كلامه هيوصل للعميل. ماتقولش إنه رد.`;

export interface RelaySender { memberId: string; familyId: string; alias: string | null }

export interface RelayPort {
  sender(userId: string): Promise<RelaySender | null>;
  partners(userId: string): Promise<FamilyPartner[]>;
  /** household_role بتاع المرسل (لاستنتاج «أخويا»). اختياري. */
  speakerRole?(userId: string): Promise<string | null>;
  pantryGranted(viewerId: string, ownerId: string): Promise<boolean>;
  pantryRows(ownerId: string): Promise<PantryRow[]>;
  /** رسايل التوجيه اللي المرسل بعتها في آخر ٢٤ ساعة. */
  dailyCount(memberId: string, sinceIso: string): Promise<number>;
  /** أعضاء البيت نفسه: «ابعت للعيلة» ماتوصلش لبيت تاني العميل عضو فيه. */
  homeMemberIds(familyId: string): Promise<string[]>;
  /** رسالة مفاجأة: إشعار للشخص لوحده، مش في شات العيلة. null = وصلت. */
  insertPrivate(row: { to_user: string; sender_id: string; title: string; message: string }): Promise<string | null>;
  insertMessage(row: { family_id: string; sender_id: string; message: string; metadata: string }): Promise<string | null>;
  sendTelegram(chatId: number, text: string): Promise<void>;
  /** A question stays open until they answer it (freeAskTracker in execAgentAsk.ts). false = it went as a plain message. */
  track?(q: { fromUserId: string; fromAlias: string | null; familyId: string; to: FamilyPartner; text: string }): Promise<boolean>;
}

const NOT_IN_FAMILY = "العميل مش في عيلة على زاد — الأداة دي للعيلات بس.";
const ALONE = "alone: مفيش حد تاني دخل عيلة العميل على زاد لسه — قول له إن الرسالة ماتبعتتش، ويبعت لهم دعوة من صفحة «عيلتي».";
const NO_KIDS = "no_kids: مفيش فرد متسجل كابن أو بنت — اسأل العميل يقول أسماءهم، ومتخمّنش.";
const NOT_ALLOWED_PANTRY = "not_allowed: الشريك ماوافقش على مشاركة المخزون — قول للعميل إن ده مش متاح، ومتخمّنش.";

function describe(r: PartnerResolution): string {
  if (r.kind === "ambiguous") {
    const names = r.candidates.map((c) => c.alias ?? c.role ?? "؟").join("، ");
    return `ambiguous: أكتر من واحد (${names}) — اسأل العميل يقصد مين، ومتخمّنش.`;
  }
  return "no_partner: ماعرفتش مين الشريك ده في عيلة العميل — اسأله يحدد الاسم.";
}

const plain = (s: string) => s.replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/\s+/g, " ").trim().toLowerCase();

/** كلام عن مفاجأة أو عيد ميلاد: شات العيلة شايفه صاحب المناسبة، فمابينزلش فيه. */
export function isSurprise(text: string): boolean {
  return /مفاجا|سربرايز|عيد ميلاد|surprise|birthday/.test(plain(text));
}

/** المفاجأة رايحة لصاحبها نفسه: «عيد ميلاد ماما» أو «مفاجأة لماما» والمستلم ماما. */
export function spoilsSurprise(text: string, names: readonly (string | null | undefined)[]): boolean {
  // الترقيم بيتشال: «مفاجأة لأحمد!» لازم تتمسك زي «مفاجأة لأحمد».
  const t = ` ${plain(text.replace(/[^\p{L}\p{M}\p{N}\s]/gu, " "))} `;
  return names.map((n) => plain(n ?? "")).filter(Boolean).some((n) =>
    ["عيد ميلاد ", "عيد ميلاد ل", "مفاجاه ", "مفاجاه ل", "سربرايز ل", "هديه ", "هديه ل"].some((p) => t.includes(`${p}${n} `)));
}

/** «العيلة»، «أفراد الأسرة»، «كلهم»: البيت كله، مش فرد اسمه كده. «أولادي» = الولاد بس. */
export function groupOf(to: string): "all" | "kids" | null {
  const t = plain(to).replace(/^ل(?=ل|كل|ا)/, "").replace(/^ل(?=[\u0621-\u064A]{4})/, "ال");
  if (/^((كل|جميع) )?((افراد|اعضاء|ناس|اهل) )?(ال)?((عيل|عايل|عائل|اسر)(ه|تي|تنا)|بيت(ي|نا)?)( كلها| كله| كلهم)?$/.test(t)) return "all";
  if (/^(ال)?(كل|جميع)(هم|نا)?$|^اهلي( كلهم)?$|^(everyone|everybody|all|family|the family|whole family)$/.test(t)) return "all";
  if (/^(كل )?(ال)?(اولاد|ولاد|عيال|اطفال)(ي|نا)?( كلهم)?$|^(the |my )?(kids|children)$/.test(t)) return "kids";
  return null;
}

const isKid = (p: FamilyPartner) =>
  [p.relation, p.role, p.householdRole].some((r) => ["son", "daughter", "child", "kid"].includes((r ?? "").toLowerCase()));

/** الأسماء في to: بفاصلة، أو «أحمد وموني» لو كل جزء منهم فرد معروف («وليد» اسم واحد). */
function splitNames(to: string, partners: readonly FamilyPartner[]): string[] {
  return to.split(/[،,]/).map((x) => x.trim()).filter(Boolean).flatMap((part) => {
    const bits = part.split(/\s+و\s*(?=\S)/).map((x) => x.trim()).filter(Boolean);
    return bits.length > 1 && bits.every((b) => resolvePartner(partners, b).kind === "ok") ? bits : [part];
  });
}

export async function execFamilyRelay(
  name: string, userId: string, input: any, port: RelayPort, now = Date.now(),
): Promise<string | undefined> {
  let targets: Array<{ to: string; partner?: FamilyPartner }> = [];
  if (name === "relay_to_partner" && typeof input?.to === "string") {
    const partners = await port.partners(userId);
    const group = groupOf(input.to);
    if (group) {
      const me = await port.sender(userId);
      if (!me) return NOT_IN_FAMILY;
      const home = new Set(await port.homeMemberIds(me.familyId));
      const people = partners.filter((p) => home.has(p.memberId) && (group === "all" || isKid(p)));
      if (people.length === 0) return group === "kids" ? NO_KIDS : ALONE;
      targets = people.map((p) => ({ to: p.label ?? p.alias ?? "فرد من العيلة", partner: p }));
    } else {
      targets = [...new Set(splitNames(input.to, partners))].map((to) => ({ to }));
      if (targets.length > 6) return "مرفوض: ٦ أشخاص في المرة بالكتير.";
    }
  }
  if (targets.length < 2 && !targets[0]?.partner) return await relayOne(name, userId, { ...input, to: targets[0]?.to ?? input?.to }, port, now);
  const sent: string[] = [];
  const failed: Array<[string, string]> = [];
  let open = false;
  const text = typeof input?.text === "string" && targets.length > 1 && isQuestion(input.text) ? toSeveral(input.text) : input?.text;
  // شات العيلة واحد للكل: الرسالة بتنزل فيه مرة واحدة (كل إدخال بيبعت إشعار لكل العيلة).
  let posted = false;
  const once: RelayPort = {
    ...port,
    async insertMessage(row) {
      if (posted) return null;
      const err = await port.insertMessage(row);
      posted = !err;
      return err;
    },
  };
  for (const { to, partner } of targets) {
    const r = await relayOne(name, userId, { ...input, to, text }, once, now, partner) ?? "";
    if (r.startsWith("sent")) {
      sent.push(to);
      open ||= r.endsWith(ASK_OPEN);
    } else failed.push([to, r]);
  }
  if (sent.length === 0) return failed[0][1];
  return `sent لـ${sent.join("، ")}` + (failed.length ? `. **مااتبعتتش** لـ${failed.map(([n, r]) => `${n} (${r})`).join("، ")} — قول للعميل كده.` : "") +
    (open ? ASK_OPEN : "");
}

/** The people a sent message did not reach, by name. */
export const relayMissed = (result: string): string | undefined =>
  /\*\*مااتبعتتش\*\* لـ(.+?) — /.exec(result)?.[1].replace(/ \([^)]*\)/g, "");

async function relayOne(
  name: string, userId: string, input: any, port: RelayPort, now: number, known?: FamilyPartner,
): Promise<string | undefined> {
  if (name !== "relay_to_partner" && name !== "ask_partner_pantry") return undefined;
  const me = await port.sender(userId);
  if (!me) return NOT_IN_FAMILY;
  const resolution: PartnerResolution = known ? { kind: "ok", partner: known } : resolvePartner(
    await port.partners(userId), typeof input?.to === "string" ? input.to : "", port.speakerRole ? await port.speakerRole(userId) : null,
  );

  if (name === "ask_partner_pantry") {
    const item = typeof input?.item === "string" ? input.item.trim() : "";
    if (!item) return "مرفوض: item ناقص.";
    const granted = resolution.kind === "ok" ? await port.pantryGranted(userId, resolution.partner.userId) : false;
    const d = decideRelay({ partner: resolution, pantryGranted: granted, dailyCount: 0, cap: RELAY_DAILY_CAP });
    if (d === "no_partner" || d === "ambiguous") return describe(resolution);
    // مش مسموح ⇒ رد ثابت من غير ما نقرا المخزون أصلاً: مفيش تسريب لوجود الصنف.
    if (d === "not_allowed" || resolution.kind !== "ok") return NOT_ALLOWED_PANTRY;
    return pantryAnswer(await port.pantryRows(resolution.partner.userId), item);
  }

  const text = typeof input?.text === "string" ? input.text.trim() : "";
  if (!text) return "مرفوض: النص ناقص.";
  if (text.length > RELAY_TEXT_MAX) return `مرفوض: الرسالة أطول من ${RELAY_TEXT_MAX} حرف.`;
  const dailyCount = await port.dailyCount(me.memberId, new Date(now - 86_400_000).toISOString());
  const d = decideRelay({ partner: resolution, pantryGranted: null, dailyCount, cap: RELAY_DAILY_CAP });
  if (d === "no_partner" || d === "ambiguous") return describe(resolution);
  if (d === "capped") return "capped: وصلت للحد اليومي لرسايل العيلة — قول للعميل يكلمه بنفسه أو يستنى بكرة.";
  if (d !== "send" || resolution.kind !== "ok") return NOT_ALLOWED_PANTRY;
  if (familyMeshEnabled() && input?.as_is !== true) {
    const calm = suggestCalmMediation(text);
    if (calm.flagged) {
      return `calmer: ماتبعتتش لسه. الكلام ممكن يجرح. اعرض على العميل الصيغة دي: «${calm.suggestedText}» واسأله: ` +
        "يبعتها، ولا يبعت كلامه زي ما هو (وقتها نادي الأداة بـas_is=true)، ولا يلغي. ماتختارش عنه.";
    }
  }
  const partner = resolution.partner;
  const surprise = isSurprise(text);
  if ((surprise || /هدي[ةه]/.test(plain(text))) && spoilsSurprise(text, [String(input.to), partner.alias, partner.label, ...(partner.aliases ?? [])])) {
    return `surprise: الرسالة عن مفاجأة ${input.to} ورايحة له هو — مااتبعتتش. اسأل العميل يقصد مين.`;
  }
  const err = surprise ? await port.insertPrivate({
    to_user: partner.userId, sender_id: me.memberId, title: me.alias ? `رسالة من ${me.alias}` : "رسالة من العيلة", message: text,
  }) : await port.insertMessage({
    family_id: me.familyId, sender_id: me.memberId, message: text,
    metadata: JSON.stringify({ relay: true, to: partner.memberId }),
  });
  if (err) return `مقدرتش أبعت الرسالة: ${err}`;
  // الإشعار (FCM) بيتبعت من تريجر chat_messages؛ التريجر مابيغطيش تليجرام، فبنبعته هنا. فشله مايلغيش الرسالة.
  let telegram: "sent" | "not_bound" | "failed" = "not_bound";
  if (isCustomerChatId(partner.chatId)) {
    try {
      await port.sendTelegram(partner.chatId!, `${me.alias ? `${me.alias}: ` : ""}${text}`);
      telegram = "sent";
    } catch (e) {
      console.error("[relay] telegram failed:", e instanceof Error ? e.message : e);
      telegram = "failed";
    }
  }
  // Both doors («اسأل هالة…» without a model, and the model's own relay) keep the question open here, once.
  const open = !!port.track && familyMeshEnabled() && isQuestion(text) &&
    await port.track({ fromUserId: userId, fromAlias: me.alias, familyId: me.familyId, to: partner, text }).catch(() => false);
  return `sent (${surprise ? "إشعار له لوحده، مش في شات العيلة" : "شات العيلة"}، تليجرام: ${telegram})${open ? ASK_OPEN : ""}`;
}

/** كلام للعميل لما الرسالة ماتبعتتش (نتيجة الأداة مكتوبة للموديل). null = سبب مش معروف. */
export function relayFailureReply(result: string): string | null {
  if (result.startsWith("ambiguous")) {
    const names = /\((.+?)\)/.exec(result)?.[1] ?? "";
    return `الرسالة **لسه مااتبعتتش**: تقصد مين${names ? ` — ${names}` : ""}؟`;
  }
  if (result.startsWith("alone")) return "الرسالة **لسه مااتبعتتش**: مفيش حد من عيلتك دخل زاد لسه. ابعتلهم دعوة من صفحة «عيلتي»، وأول ما يدخلوا أوصّلهم أي رسالة.";
  if (result.startsWith("no_kids")) return "الرسالة **لسه مااتبعتتش**: مش عارف مين ولادك على زاد. قولّي أساميهم زي ما هي في العيلة.";
  if (result.startsWith("no_partner")) return "الرسالة **لسه مااتبعتتش**: مش لاقي الشخص ده في عيلتك على زاد. قولّي اسمه زي ما هو مكتوب في العيلة.";
  if (result.startsWith("calmer")) {
    return `الرسالة **لسه مااتبعتتش**: الكلام ممكن يجرح. أبعتها كده: «${/«(.+?)»/.exec(result)?.[1] ?? ""}»، ولا زي ما كتبتها، ولا ألغيها؟`;
  }
  if (result.startsWith("surprise")) return "الرسالة **لسه مااتبعتتش**: دي عن المفاجأة ورايحة لصاحبها نفسه. أبعتها لمين؟";
  if (result.startsWith("capped")) return "الرسالة **لسه مااتبعتتش**: وصلنا لحد رسايل العيلة النهارده، كلّمه إنت أو نبعتها بكرة.";
  if (result.startsWith("العميل مش في عيلة")) return "الرسالة **لسه مااتبعتتش**: لسه مفيش عيلة مربوطة بحسابك. ضيف الشخص من «العيلة» في التطبيق وبعدها أوصّله أي رسالة.";
  return null;
}

async function telegramSend(chatId: number, text: string): Promise<void> {
  const token = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
  if (!token) throw new Error("TELEGRAM_BOT_TOKEN not set");
  const res = await tokenlessFetch(token)(`https://api.telegram.org/bot${token}/sendMessage`, {
    method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ chat_id: chatId, text }),
  });
  const body = await res.json().catch(() => null) as { ok?: boolean } | null;
  if (!res.ok || body?.ok !== true) throw new Error(`Telegram sendMessage failed (${res.status})`);
}

export function supabaseRelayPort(sb: SupabaseClient): RelayPort {
  const scopes = new Map<string, Promise<FamilyScope>>(); // بوابة القراية الواحدة: تحميلة لكل مشاهد
  return {
    async sender(userId) {
      const { data } = await sb.from("family_members").select("id,family_id,alias").eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      const m = data as { id?: string; family_id?: string; alias?: string | null } | null;
      return m?.id && m.family_id ? { memberId: m.id, familyId: m.family_id, alias: m.alias ?? null } : null;
    },
    async partners(userId) {
      const { data } = await sb.rpc("zad_family_partners", { p_user: userId });
      const rows = (data ?? []) as Array<{ user_id: string; member_id: string; alias: string | null; role: string | null; chat_id: number | string | null; household_role?: string | null }>;
      const uids = [...new Set(rows.map((r) => r.user_id).filter(Boolean))];
      const [rel, hhRes, profRes, persRes] = await Promise.all([
        loadRelations(sb, userId).catch(() => new Map<string, { relation: string; label: string | null }>()),
        Promise.resolve(
          sb.from("zad_household_members")
            .select("display_name,relation,linked_user_id,family_member_id,person_id")
            .eq("user_id", userId)
            .is("archived_at", null),
        ).catch(() => ({ data: [] })),
        uids.length
          ? Promise.resolve(
            sb.from("zad_customer_profile").select("user_id,household_role,preferred_name").in("user_id", uids),
          ).catch(() => ({ data: [] }))
          : Promise.resolve({ data: [] }),
        uids.length
          ? Promise.resolve(
            sb.from("zad_persons").select("id,display_name,linked_user_id").in("linked_user_id", uids).is("archived_at", null),
          ).catch(() => ({ data: [] }))
          : Promise.resolve({ data: [] }),
      ]);
      const profByUid = new Map(
        ((profRes as { data?: unknown[] | null })?.data ?? [] as Array<{ user_id: string; household_role?: string | null; preferred_name?: string | null }>)
          .map((p: any) => [p.user_id as string, p]),
      );
      const persons = ((persRes as { data?: unknown[] | null })?.data ?? []) as Array<{ id: string; display_name?: string | null; linked_user_id?: string | null }>;
      const uidByPersonId = new Map(persons.filter((p) => p.linked_user_id).map((p) => [p.id, p.linked_user_id as string]));
      const personByUid = new Map(persons.filter((p) => p.linked_user_id).map((p) => [p.linked_user_id as string, p]));
      const uidByMemberId = new Map(rows.map((r) => [r.member_id, r.user_id]));
      const hhByUid = new Map<string, Array<{ display_name?: string | null; relation?: string | null }>>();
      for (const h of ((hhRes as { data?: unknown[] | null })?.data ?? []) as Array<{
        display_name?: string | null; relation?: string | null; linked_user_id?: string | null; family_member_id?: string | null; person_id?: string | null;
      }>) {
        const uid = h.linked_user_id ??
          (h.family_member_id ? uidByMemberId.get(h.family_member_id) : undefined) ??
          (h.person_id ? uidByPersonId.get(h.person_id) : undefined);
        if (!uid) continue;
        hhByUid.set(uid, [...(hhByUid.get(uid) ?? []), h]);
      }
      return rows.map((r) => {
        const rRel = rel.get(r.user_id);
        const prof = profByUid.get(r.user_id) as { household_role?: string | null; preferred_name?: string | null } | undefined;
        const person = personByUid.get(r.user_id);
        const hhList = hhByUid.get(r.user_id) ?? [];
        const hhRel = hhList.find((h) => h.relation)?.relation ?? null;
        const aliases = [...new Set(
          [r.alias, prof?.preferred_name, person?.display_name, ...hhList.map((h) => h.display_name), rRel?.label]
            .map((x) => (x ?? "").trim())
            .filter((x) => x && x !== "فرد من العيلة"),
        )];
        return {
          userId: r.user_id,
          memberId: r.member_id,
          alias: r.alias,
          role: r.role,
          householdRole: r.household_role ?? prof?.household_role ?? null,
          relation: rRel?.relation ?? hhRel ?? null,
          label: rRel?.label ?? null,
          ...(aliases.length ? { aliases } : {}),
          chatId: r.chat_id === null ? null : Number(r.chat_id),
        };
      });
    },
    async homeMemberIds(familyId) {
      const { data } = await sb.from("family_members").select("id").eq("family_id", familyId);
      return ((data ?? []) as Array<{ id: string }>).map((m) => m.id);
    },
    async speakerRole(userId) {
      const { data } = await sb.from("zad_customer_profile").select("household_role").eq("user_id", userId).maybeSingle();
      return (data as { household_role?: string | null } | null)?.household_role ?? null;
    },
    async pantryGranted(viewerId, ownerId) {
      let sc = scopes.get(viewerId);
      if (!sc) scopes.set(viewerId, sc = loadFamilyScope(sb, viewerId));
      return (await sc).grants(ownerId, "pantry");
    },
    async pantryRows(ownerId) {
      const { data } = await sb.from("zad_inventory").select("item_name,quantity").eq("user_id", ownerId);
      return (data ?? []) as PantryRow[];
    },
    async dailyCount(memberId, sinceIso) {
      const [chat, own] = await Promise.all([
        sb.from("chat_messages").select("id", { count: "exact", head: true })
          .eq("sender_id", memberId).gte("created_at", sinceIso).like("metadata", '%"relay":true%'),
        sb.from("app_notifications").select("id", { count: "exact", head: true })
          .gte("created_at", sinceIso).like("dedupe_key", `relay_private:${memberId}:%`),
      ]);
      return (chat.count ?? 0) + (own.count ?? 0);
    },
    async insertPrivate(row) {
      const { error } = await sb.from("app_notifications").insert({
        user_id: row.to_user, title: row.title, message: row.message, dedupe_key: `relay_private:${row.sender_id}:${crypto.randomUUID()}`,
      });
      return error ? error.message : null;
    },
    async insertMessage(row) {
      const { error } = await sb.from("chat_messages").insert({ ...row, message_type: "TEXT" });
      return error ? error.message : null;
    },
    sendTelegram: telegramSend,
  };
}
