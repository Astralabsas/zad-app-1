// الدعم بين العميل وشات الأدمن (20261206100000): التذكرة، رسايل المحادثة الحية، رد الأدمن، والإغلاق.
// الإرسال (تليجرام وإشعار الجهاز) بيتمرر من index.ts.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { resolveChatId } from "./boundChats.ts";
import { clampForTelegram } from "./context.ts";
import type { InlineKeyboardButton } from "./telegram.ts";
import { aboutTicket, formatLookup, SUPPORT_TEXT, ticketButtons, ticketCard, type TicketRow } from "./supportDesk.ts";

type Send = (chatId: number, text: string, keyboard?: InlineKeyboardButton[][]) => Promise<void>;
type Push = (userId: string, title: string, body: string) => void;

/** ردود ثابتة للعميل في المحادثة الحية. */
export const LIVE_TEXT = {
  opened: "حوّلتك لموظف دعم. اكتب رسالتك هنا وهتوصله، ومساعد زاد ساكت لحد ما المحادثة تتقفل. للإنهاء: /end",
  already: "إنت بالفعل في محادثة مع موظف دعم. للإنهاء: /end",
  openFailed: "مقدرتش أحولك دلوقتي — جرّب تاني بعد دقيقة.",
  ended: "قفلت المحادثة مع موظف الدعم. مساعد زاد معاك تاني.",
  notLive: "مفيش محادثة مفتوحة مع الدعم.",
  textOnly: "موظف الدعم بيستقبل رسايل مكتوبة بس. اكتبها، أو ابعت /end ترجع للمساعد.",
  sayFailed: "رسالتك ماوصلتش للدعم — ابعتها تاني.",
  needLink: "عشان تكلم موظف دعم اربط حسابك الأول: اعمل كود من تطبيق زاد وابعت /start الكود",
} as const;

export const END_KEYBOARD: InlineKeyboardButton[][] = [[{ text: "إنهاء المحادثة مع الدعم", callback_data: "se:end" }]];

/** رد 4xx من تليجرام = الرسالة اترفضت أكيد. أي حاجة تانية (مهلة، شبكة، 5xx) = ممكن تكون وصلت، فالحجز يفضل ماتتبعتش مرتين. */
const definitelyRejected = (e: unknown) => /\(4\d\d\)/.test(e instanceof Error ? e.message : "");

/** تذكرة واحدة = رسالة واحدة: الصف بيتحجز قبل الإرسال، وفشل الإرسال المؤكد بس بيفك الحجز، والخطأ بيترمي. */
export async function sendTicketToAdmin(sb: SupabaseClient, ticketId: string, adminChat: number | null, send: Send): Promise<boolean> {
  // من غير شات أدمن المحادثة الحية بتتقفل على طول، عشان ماتبلعش رسايل محدش هيقراها.
  if (adminChat === null) {
    await sb.rpc("zad_support_close", { p_ticket: ticketId, p_by: "unavailable" });
    return false;
  }
  const { data, error } = await sb.from("zad_support_tickets")
    .update({ admin_notified_at: new Date().toISOString() })
    .eq("id", ticketId).is("admin_notified_at", null)
    .select("id,user_id,subject,message,conversation,contact_email,app_version,device,crash_log,live");
  if (error) throw new Error(`ticket claim failed: ${error.message}`);
  const ticket = (data as TicketRow[] | null)?.[0];
  if (!ticket) return false;
  try {
    await send(adminChat, clampForTelegram(ticketCard(ticket)), ticketButtons(ticket.id, ticket.live === true));
  } catch (e) {
    if (definitelyRejected(e)) await sb.from("zad_support_tickets").update({ admin_notified_at: null }).eq("id", ticketId);
    throw e;
  }
  // Who is asking, right after the ticket. The ticket already arrived, so a failure here is only logged.
  await sendCustomerCard(sb, ticket, adminChat, send).catch((e) => console.error("[support_ticket] customer card failed:", (e as Error)?.message));
  return true;
}

/** The same card as /support (its lookup is logged there too), with the account's email. A Reply to it answers the ticket. */
async function sendCustomerCard(sb: SupabaseClient, ticket: TicketRow & { user_id?: string }, adminChat: number, send: Send): Promise<void> {
  if (!ticket.user_id) return;
  await send(adminChat, clampForTelegram(aboutTicket(ticket.id, await customerCard(sb, ticket.user_id, adminChat))), ticketButtons(ticket.id, ticket.live === true));
}

async function customerCard(sb: SupabaseClient, userId: string, adminChat: number): Promise<string> {
  const [card, account] = await Promise.all([
    sb.rpc("zad_support_lookup", { p_admin_chat: adminChat, p_query: userId }),
    sb.auth.admin.getUserById(userId),
  ]);
  if (card.error) throw new Error(card.error.message);
  return `بيانات العميل\nالإيميل: ${account.data?.user?.email ?? "مش معروف"}\n${formatLookup(card.data as Record<string, unknown> | null)}`;
}

/** «مين العميل» on a ticket message: who sent that ticket, as a message a Reply to still answers the ticket. */
export async function whoIsTicket(sb: SupabaseClient, ticketId: string, adminChat: number): Promise<string> {
  const { data, error } = await sb.from("zad_support_tickets").select("user_id").eq("id", ticketId).maybeSingle();
  if (error) throw new Error(error.message);
  const userId = (data as { user_id?: string | null } | null)?.user_id;
  return aboutTicket(ticketId, userId ? await customerCard(sb, userId, adminChat) : SUPPORT_TEXT.noCustomer);
}

interface MessageRow {
  ticket_id: string;
  user_id: string;
  sender: "customer" | "agent" | "system";
  via: string;
  body: string;
}

/** رسالة عميل ⇒ شات الأدمن. إغلاق ⇒ الأدمن، والعميل (لو مش هو اللي قفل). مرة واحدة لكل رسالة. */
export async function relaySupportMessage(
  sb: SupabaseClient,
  messageId: number,
  adminChat: number | null,
  send: Send,
  push: Push,
): Promise<boolean> {
  const { data, error } = await sb.from("zad_support_messages")
    .update({ relayed_at: new Date().toISOString() })
    .eq("id", messageId).is("relayed_at", null)
    .select("ticket_id,user_id,sender,via,body");
  if (error) throw new Error(`message claim failed: ${error.message}`);
  const m = (data as MessageRow[] | null)?.[0];
  if (!m || m.sender === "agent") return false;
  const toAdmin = async (text: string, live: boolean) => {
    if (adminChat !== null) await send(adminChat, clampForTelegram(aboutTicket(m.ticket_id, text)), ticketButtons(m.ticket_id, live));
  };
  if (m.sender === "customer") {
    try {
      await toAdmin(`العميل: ${m.body}`, true);
    } catch (e) {
      if (definitelyRejected(e)) await sb.from("zad_support_messages").update({ relayed_at: null }).eq("id", messageId);
      throw e;
    }
    return true;
  }
  await toAdmin(m.body, false);
  if (m.via === "customer") return true;
  // رسالة واحدة للعميل على قناة التذكرة: تليجرام للتذكرة اللي فتحها منه، وإشعار الجهاز لغير كده.
  const { data: ticket } = await sb.from("zad_support_tickets").select("live_channel").eq("id", m.ticket_id).maybeSingle();
  if ((ticket as { live_channel?: string } | null)?.live_channel !== "telegram") {
    push(m.user_id, "محادثة الدعم", m.body);
    return true;
  }
  try {
    const chatId = await resolveChatId(sb, m.user_id);
    if (chatId === null) push(m.user_id, "محادثة الدعم", m.body);
    else await send(chatId, m.body);
  } catch (e) {
    console.error("[support] close notice failed:", e instanceof Error ? e.message : e);
    await toAdmin("العميل ماوصلوش على تليجرام إن المحادثة اتقفلت.", false);
  }
  return true;
}

/**
 * رد الأدمن للعميل: رسالة في المحادثة وصف صامت في صندوق التطبيق (zad_support_reply، مرة واحدة لكل رسالة أدمن)،
 * وبعدها وصول واحد مرئي على قناة التذكرة (تليجرام الخاص أو إشعار الجهاز). بيرجع اللي يتقال للأدمن، أو null لو مفيش حاجة تتقال (اتبعت قبل كده، أو محادثة حية ووصلت).
 */
export async function deliverSupportReply(
  sb: SupabaseClient,
  reply: { adminChat: number; messageId: number; ticketId: string; text: string },
  send: Send,
  push: Push,
): Promise<string | null> {
  const told = (text: string) => aboutTicket(reply.ticketId, text);
  const { data, error } = await sb.rpc("zad_support_reply", {
    p_admin_chat: reply.adminChat, p_message_id: reply.messageId, p_ticket: reply.ticketId, p_body: reply.text,
  });
  const result = data as { ok?: boolean; reason?: string; user_id?: string; subject?: string; live?: boolean; channel?: string } | null;
  if (error || !result) {
    console.error("[support] reply failed:", error?.message);
    return told("الرد ماوصلش للعميل — ابعته تاني.");
  }
  if (result.reason === "duplicate") return null;
  if (!result.ok || !result.user_id) {
    return told(
      result.reason === "no_ticket"
        ? "الرد ماتبعتش: التذكرة مش موجودة (الحساب ممكن يكون اتمسح)."
        : "الرد ماتبعتش: لازم يكون نص من ١ لـ٣٥٠٠ حرف.",
    );
  }
  // رد واحد على قناة التذكرة (الإشعار في صندوق التطبيق صامت، اتكتب في zad_support_reply): تليجرام للتذكرة اللي
  // فتحها العميل منه، وإشعار الجهاز لغير كده. لو تليجرام مش واصل نرجع للإشعار عشان الرد مايضيعش.
  const { data: row } = await sb.from("zad_support_tickets").select("app_version").eq("id", reply.ticketId).maybeSingle();
  const onTelegram = (result.live === true && result.channel === "telegram") || (row as { app_version?: string } | null)?.app_version === "agent";
  const pushIt = () => push(result.user_id!, "رد من فريق دعم زاد", reply.text);
  if (!onTelegram) {
    pushIt();
    return result.live ? null : told("الرد وصل العميل في التطبيق.");
  }
  try {
    const chatId = await resolveChatId(sb, result.user_id);
    if (chatId === null) {
      pushIt();
      return told("الرد وصل العميل في التطبيق (مفيش تليجرام خاص مربوط).");
    }
    // محادثة حية من تليجرام: رد العميل هيروح للمساعد، فبنقوله يرد منين.
    const live = result.live === true;
    const text = live
      ? `الدعم: ${reply.text}`
      : `رد فريق دعم زاد على «${result.subject ?? ""}»:\n\n${reply.text}`;
    await send(chatId, clampForTelegram(text), live ? END_KEYBOARD : undefined);
    // في المحادثة الحية السكوت = وصلت؛ تأكيد على كل سطر هيزحم الشات.
    return live ? null : told("الرد وصل العميل على تليجرام.");
  } catch (e) {
    console.error("[support] telegram delivery failed:", e instanceof Error ? e.message : e);
    pushIt();
    return told("الرد ماوصلش على تليجرام العميل، اتبعت إشعار على الجهاز.");
  }
}

/** زرار «إنهاء المحادثة» عند الأدمن. null = اتقفلت (تأكيدها بييجي من رسالة الإغلاق). */
export async function closeByAdmin(sb: SupabaseClient, ticketId: string): Promise<string | null> {
  const { data, error } = await sb.rpc("zad_support_close", { p_ticket: ticketId, p_by: "admin" });
  if (error) return aboutTicket(ticketId, "الإغلاق ماتمش — دوس تاني.");
  return (data as { ok?: boolean } | null)?.ok ? null : aboutTicket(ticketId, "المحادثة مقفولة بالفعل.");
}

/**
 * رسالة من عميل في الشات الخاص: `pass` = مفيش محادثة حية من تليجرام، تكمل للمساعد. أي حاجة تانية = المساعد ساكت.
 */
export async function liveCustomerMessage(
  sb: SupabaseClient,
  userId: string,
  msg: { text?: string; messageId: number },
): Promise<"pass" | "relayed" | "textOnly" | "sayFailed"> {
  const { data: live, error } = await sb.rpc("zad_support_live", { p_user: userId });
  if (error) console.error("[support] live lookup failed:", error.message);
  if ((live as { channel?: string } | null)?.channel !== "telegram") return "pass";
  if (!msg.text) return "textOnly";
  const said = await sb.rpc("zad_support_say", { p_user: userId, p_text: msg.text, p_via: "telegram", p_key: `tg:${msg.messageId}` });
  if (said.error) return "sayFailed";
  return (said.data as { ok?: boolean } | null)?.ok ? "relayed" : "pass";
}

export async function openFromTelegram(sb: SupabaseClient, userId: string): Promise<keyof typeof LIVE_TEXT> {
  const { data, error } = await sb.rpc("zad_support_open_live", { p_user: userId, p_channel: "telegram" });
  const r = data as { ok?: boolean; already?: boolean } | null;
  if (error || !r?.ok) return "openFailed";
  return r.already ? "already" : "opened";
}

export async function endByCustomer(sb: SupabaseClient, userId: string): Promise<keyof typeof LIVE_TEXT> {
  const { data: live } = await sb.rpc("zad_support_live", { p_user: userId });
  const ticket = (live as { ticket_id?: string } | null)?.ticket_id;
  if (!ticket) return "notLive";
  const { error } = await sb.rpc("zad_support_close", { p_ticket: ticket, p_by: "customer" });
  return error ? "openFailed" : "ended";
}
