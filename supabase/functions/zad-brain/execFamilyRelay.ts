// execFamilyRelay.ts — أداتين العقل لشريك العيلة (E24.1b، docs/agent/E24_PHASE1_SPEC.md):
//   relay_to_partner { to, text }   ⇒ رسالة في شات العيلة (+ تليجرام الشريك لو متربط).
//   ask_partner_pantry { to, item } ⇒ available | missing | not_allowed (موافقة 'pantry' من الشريك).
// السيرفر هو الباب الوحيد: التطبيق والبوت بيوصلوا هنا من agent_turn. القرار في _shared/familyRelay.ts (خالص).
// الـI/O ورا RelayPort عشان التست يشتغل من غير قاعدة بيانات.

import { isCustomerChatId } from "../_shared/telegramChat.ts";
import { loadRelations } from "../_shared/familyMembers.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import {
  decideRelay, type FamilyPartner, type PantryRow, pantryAnswer, type PartnerResolution, RELAY_DAILY_CAP, resolvePartner,
} from "../_shared/familyRelay.ts";

export const RELAY_TEXT_MAX = 500;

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
  insertMessage(row: { family_id: string; sender_id: string; message: string; metadata: string }): Promise<string | null>;
  sendTelegram(chatId: number, text: string): Promise<void>;
}

const NOT_ALLOWED_PANTRY = "not_allowed: الشريك ماوافقش على مشاركة المخزون — قول للعميل إن ده مش متاح، ومتخمّنش.";

function describe(r: PartnerResolution): string {
  if (r.kind === "ambiguous") {
    const names = r.candidates.map((c) => c.alias ?? c.role ?? "؟").join("، ");
    return `ambiguous: أكتر من واحد (${names}) — اسأل العميل يقصد مين، ومتخمّنش.`;
  }
  return "no_partner: ماعرفتش مين الشريك ده في عيلة العميل — اسأله يحدد الاسم.";
}

export async function execFamilyRelay(
  name: string, userId: string, input: any, port: RelayPort, now = Date.now(),
): Promise<string | undefined> {
  if (name !== "relay_to_partner" && name !== "ask_partner_pantry") return undefined;
  const me = await port.sender(userId);
  if (!me) return "العميل مش في عيلة على زاد — الأداة دي للعيلات بس.";
  const resolution = resolvePartner(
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
  const partner = resolution.partner;
  const err = await port.insertMessage({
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
  return `sent (شات العيلة، تليجرام: ${telegram})`;
}

async function telegramSend(chatId: number, text: string): Promise<void> {
  const token = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
  if (!token) throw new Error("TELEGRAM_BOT_TOKEN not set");
  const res = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
    method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ chat_id: chatId, text }),
  });
  const body = await res.json().catch(() => null) as { ok?: boolean } | null;
  if (!res.ok || body?.ok !== true) throw new Error(`Telegram sendMessage failed (${res.status})`);
}

export function supabaseRelayPort(sb: SupabaseClient): RelayPort {
  return {
    async sender(userId) {
      const { data } = await sb.from("family_members").select("id,family_id,alias").eq("user_id", userId).eq("is_home", true).limit(1).maybeSingle();
      const m = data as { id?: string; family_id?: string; alias?: string | null } | null;
      return m?.id && m.family_id ? { memberId: m.id, familyId: m.family_id, alias: m.alias ?? null } : null;
    },
    async partners(userId) {
      const { data } = await sb.rpc("zad_family_partners", { p_user: userId });
      const rel = await loadRelations(sb, userId).catch(() => new Map<string, { relation: string; label: string | null }>());
      return ((data ?? []) as Array<{ user_id: string; member_id: string; alias: string | null; role: string | null; chat_id: number | string | null; household_role?: string | null }>)
        .map((r) => ({
          userId: r.user_id, memberId: r.member_id, alias: r.alias, role: r.role, householdRole: r.household_role ?? null,
          relation: rel.get(r.user_id)?.relation ?? null, label: rel.get(r.user_id)?.label ?? null,
          chatId: r.chat_id === null ? null : Number(r.chat_id),
        }));
    },
    async speakerRole(userId) {
      const { data } = await sb.from("zad_customer_profile").select("household_role").eq("user_id", userId).maybeSingle();
      return (data as { household_role?: string | null } | null)?.household_role ?? null;
    },
    async pantryGranted(viewerId, ownerId) {
      const { data } = await sb.rpc("zad_family_share_granted", { p_viewer: viewerId, p_owner: ownerId, p_scope: "pantry" });
      return data === true;
    },
    async pantryRows(ownerId) {
      const { data } = await sb.from("zad_inventory").select("item_name,quantity").eq("user_id", ownerId);
      return (data ?? []) as PantryRow[];
    },
    async dailyCount(memberId, sinceIso) {
      const { count } = await sb.from("chat_messages").select("id", { count: "exact", head: true })
        .eq("sender_id", memberId).gte("created_at", sinceIso).like("metadata", '%"relay":true%');
      return count ?? 0;
    },
    async insertMessage(row) {
      const { error } = await sb.from("chat_messages").insert({ ...row, message_type: "TEXT" });
      return error ? error.message : null;
    },
    sendTelegram: telegramSend,
  };
}
