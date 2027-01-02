// supportDesk.ts — مكتب الدعم في شات الأدمن (طلب المالك ٧/١١، migration 20261107123000).
//
//   /support <ID أو إيميل>   ⇒ الحالة التقنية للحساب (مفيش فلوس ولا مشتريات — الدالة نفسها مابترجعهاش)
//   /extend <ID> <أيام> [باقة] ⇒ زرار تأكيد، والتجديد بيحصل بس بعد الضغطة
//
// شات الأدمن بس (ZAD_ADMIN_CHAT_ID، ومش شات عميل) — البوت بيتحقق في الأمر وفي الزرار الاتنين. كل بحث وتجديد متسجل.

export type SupportCommand =
  | { kind: "lookup"; query: string }
  | { kind: "extend"; userId: string; days: number; tier: string | null }
  | { kind: "usage"; command: "support" | "extend" };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TIERS = new Set(["starter", "plus", "pro"]);

/** [command] = اسم الأمر من غير /، [args] = الباقي (grammy's ctx.match). */
export function parseSupportCommand(command: "support" | "extend", args: string): SupportCommand {
  const parts = args.trim().split(/\s+/).filter(Boolean);
  if (command === "support") {
    const q = parts[0] ?? "";
    return q && (UUID.test(q) || /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(q))
      ? { kind: "lookup", query: q.toLowerCase() }
      : { kind: "usage", command };
  }
  const [id, daysRaw, tierRaw] = parts;
  const days = Number(daysRaw);
  const tier = tierRaw ? tierRaw.toLowerCase() : null;
  if (!id || !UUID.test(id) || !Number.isInteger(days) || days < 1 || days > 90 || (tier && !TIERS.has(tier))) {
    return { kind: "usage", command };
  }
  return { kind: "extend", userId: id.toLowerCase(), days, tier };
}

/**
 * ردود شات الأدمن الثابتة. مالهاش نسخ لهجات عن قصد (botDialect_test بيطلبها لكل ctx.reply حرفي): دي مابتروحش لعميل،
 * بتروح للمالك في شات الأدمن بس.
 */
export const SUPPORT_TEXT = {
  lookupFailed: "البحث وقع — جرّب تاني.",
  extendFailed: "التجديد وقع — جرّب تاني.",
  cancelled: "اتلغى.",
  replyTextOnly: "الرد على التذكرة لازم يكون نص — ماتبعتش حاجة للعميل.",
  noCustomer: "التذكرة دي مش مربوطة بحساب — مفيش بيانات عميل.",
  help: "ده شات الأدمن. عشان ترد على عميل: Reply على رسالة التذكرة بتاعته. عشان تعرف هو مين: زرار «مين العميل» تحت التذكرة، " +
    "أو Reply على التذكرة بـ/support. بحث بحساب: /support <ID أو إيميل>.",
} as const;

export const SUPPORT_USAGE = {
  support: "الاستخدام: /support <ID أو إيميل الحساب>",
  extend: "الاستخدام: /extend <ID> <أيام ١–٩٠> [starter|plus|pro]",
} as const;

/** زرار التأكيد: `sx:<uuid>:<days>:<tier|->` (٦٤ بايت حد تليجرام — ده ٤٦ بالكتير). */
export function extendCallback(userId: string, days: number, tier: string | null): string {
  return `sx:${userId}:${days}:${tier ?? "-"}`;
}

export function parseExtendCallback(data: string): { userId: string; days: number; tier: string | null } | null {
  const m = /^sx:([0-9a-f-]{36}):(\d{1,2}):(starter|plus|pro|-)$/.exec(data);
  if (!m || !UUID.test(m[1])) return null;
  const days = Number(m[2]);
  if (days < 1 || days > 90) return null;
  return { userId: m[1], days, tier: m[3] === "-" ? null : m[3] };
}

const day = (iso: unknown) => typeof iso === "string" && iso ? iso.slice(0, 10) : "—";

const BANK: Record<string, string> = {
  "bank.flowing": "شغالة",
  "bank.off": "مقفولة (صلاحية الإشعارات مش مفعّلة)",
  "bank.stalled": "واقفة (مفيش إشعارات من ١٢ ساعة)",
};

/** رد /support. [r] = zad_support_lookup. */
export function formatLookup(r: Record<string, unknown> | null): string {
  if (!r || r.found !== true) return "مالقيتش حساب بالـID أو الإيميل ده.";
  const failed = (r.brain_failed_7d && typeof r.brain_failed_7d === "object") ? r.brain_failed_7d as Record<string, number> : {};
  const failedLine = Object.keys(failed).length
    ? Object.entries(failed).map(([k, n]) => `${k} ×${n}`).join("، ")
    : "مفيش";
  const tickets = Array.isArray(r.tickets) ? r.tickets as Array<{ at?: string; subject?: string; status?: string }> : [];
  const bank = typeof r.bank_last === "string" ? (BANK[r.bank_last] ?? r.bank_last) : "مفيش إشارة";
  const premium = typeof r.tier === "string" && r.tier !== "free";
  const where = [r.city, r.country].filter((x) => typeof x === "string" && x).join("، ") || "؟";
  const fam = r.family && typeof r.family === "object" ? r.family as { role?: string; members?: number; admin?: string } : null;
  return [
    `${r.name ? `${r.name} · ` : ""}${r.user_id}`,
    `اتسجل ${day(r.created_at)} · ${where} · لغة ${r.ui_language ?? "؟"} · توقيت ${r.timezone ?? "؟"}`,
    `الباقة: ${premium ? `Premium (${r.tier})${r.tier_expires_at ? ` لحد ${day(r.tier_expires_at)}` : ""}` : "مجانية"} · فاضل شات ${r.chat_left ?? "—"}، تصوير ${r.scan_left ?? "—"}`,
    `آخر شات: ${day(r.last_chat)} · آخر فتح للتطبيق: ${day(r.last_open)} (آخر نشاط ${day(r.last_event)})`,
    `العيلة: ${fam ? `${fam.role ?? "عضو"}${fam.admin ? ` عند ${fam.admin}` : ""} · ${fam.members ?? 1} أعضاء` : "مفيش"}`,
    `قراية البنك: ${bank}${r.bank_last_at ? ` (${day(r.bank_last_at)})` : ""}`,
    `تليجرام: ${r.telegram ? "مربوط" : "مش مربوط"}`,
    `العقل آخر ٧ أيام: ${r.brain_runs_7d ?? 0} لفة، أعطال: ${failedLine}`,
    `التذاكر: ${tickets.length ? tickets.map((t) => `${day(t.at)} ${t.subject ?? ""} (${t.status ?? "?"})`).join(" · ") : "مفيش"}`,
    "",
    "حالة تقنية بس — مفيش معاملات ولا مبالغ ولا مشتريات. البحث ده اتسجل.",
  ].join("\n");
}

/** رد التجديد بعد الضغطة. [r] = zad_support_extend. */
export function formatExtend(r: Record<string, unknown> | null): string {
  if (!r || r.ok !== true) {
    const reason = String(r?.reason ?? "مش معروف");
    return `ماتجددش: ${reason === "no_such_user" ? "الحساب مش موجود" : reason === "unknown_tier" ? "الباقة مش موجودة" : reason}.`;
  }
  if (r.applied === false) {
    return `ماتغيّرش: ${r.reason === "higher_plan_active" ? "عنده باقة أعلى لسه شغالة" : String(r.reason ?? "نفس الحالة")}.`;
  }
  return `اتجدد: ${r.tier} لحد ${day(r.until)}. التجديد اتسجل.`;
}

// ── تذاكر الدعم في شات الأدمن (20261206100000) ──────────────────────────────
// كل تذكرة جديدة (فورم التطبيق، شات زاد، البوت) بتوصل رسالة واحدة. الأدمن يرد بزرار «رد» أو بـReply على
// الرسالة. رقم التذكرة في أول سطر (إحنا اللي بنكتبه)، فمفيش تخزين لأرقام الرسايل.

const CARD = "تذكرة دعم";
const PROMPT = "رد على التذكرة";

export interface TicketRow {
  id: string;
  live?: boolean;
  subject: string;
  message: string;
  conversation?: Array<{ text?: unknown; isUser?: unknown }> | null;
  contact_email?: string | null;
  app_version?: string | null;
  device?: string | null;
  crash_log?: string | null;
}

const cut = (text: string, max: number) => text.length <= max ? text : `${text.slice(0, max)}… (مقصوص)`;

/**
 * رسالة التذكرة، تحت حد تليجرام (٤٠٩٦). تذاكر شات زاد والبوت (app_version=agent): الرقم والقناة والكلام بس —
 * «المحادثة» هناك هي شات العميل العادي. طلب الموظف المباشر (live): كمان محادثة مساعد الدعم. تذاكر فورم الدعم:
 * كمان الإيميل والنسخة والجهاز، وسجل الأعطال بيتقال إنه مرفق من غير ما يتبعت.
 */
export function ticketCard(t: TicketRow): string {
  const agent = t.app_version === "agent";
  const live = t.app_version === "live";
  const where = t.device === "telegram" ? "بوت تليجرام" : "التطبيق";
  const channel = live
    ? `محادثة مباشرة من ${where}`
    : !agent
    ? "فورم الدعم في التطبيق"
    : t.device === "telegram"
    ? "بوت تليجرام"
    : "شات زاد في التطبيق";
  const head = [`${CARD} ${t.id}`, `القناة: ${channel}`];
  if (!agent && !live) {
    if (t.contact_email) head.push(`إيميل العميل: ${cut(t.contact_email, 120)}`);
    const app = [t.app_version, t.device].filter(Boolean).join(" · ");
    if (app) head.push(`التطبيق: ${cut(app, 170)}`);
    if (t.crash_log?.trim()) head.push("فيه سجل أعطال مرفق (في الإيميل وجدول التذاكر).");
  }
  const parts = [head.join("\n"), `الموضوع: ${cut(t.subject, 200)}\n${cut(t.message, 2000)}`];
  const turns = agent ? [] : (Array.isArray(t.conversation) ? t.conversation : [])
    .filter((m) => typeof m?.text === "string" && m.text)
    .map((m) => `${m.isUser === true ? "العميل" : "الدعم"}: ${cut(String(m.text), 400)}`);
  const kept: string[] = [];
  let room = 3700 - parts.join("\n\n").length;
  for (const line of turns.reverse()) {
    if (line.length + 1 > room) break;
    room -= line.length + 1;
    kept.unshift(line);
  }
  if (kept.length) {
    parts.push(`${kept.length < turns.length ? "آخر المحادثة" : "المحادثة"} مع مساعد الدعم:\n${kept.join("\n")}`);
  }
  parts.push(
    t.live
      ? "العميل مستني دلوقتي: Reply على أي رسالة من التذكرة دي. «إنهاء المحادثة» بيرجّعه للمساعد."
      : "للرد على العميل: Reply على الرسالة دي أو زرار «رد».",
  );
  return parts.join("\n\n");
}

/** أزرار رسايل التذكرة في شات الأدمن: `st:<uuid>` رد، `si:<uuid>` مين العميل، `sc:<uuid>` إنهاء المحادثة الحية. */
export function ticketButtons(ticketId: string, live: boolean): Array<Array<{ text: string; callback_data: string }>> {
  return [[
    { text: "رد", callback_data: `st:${ticketId}` },
    { text: "مين العميل", callback_data: `si:${ticketId}` },
    ...(live ? [{ text: "إنهاء المحادثة", callback_data: `sc:${ticketId}` }] : []),
  ]];
}

/** أي رسالة للأدمن عن تذكرة: رقمها في أول سطر، فالـReply عليها بيوصل لعميلها. */
export const aboutTicket = (ticketId: string, text: string) => `${CARD} ${ticketId}\n\n${text}`;

export const replyPrompt = (ticketId: string) => `${PROMPT} ${ticketId}\nاكتب ردك كـReply على الرسالة دي.`;

/** رقم التذكرة من أول سطر في كارت التذكرة أو طلب الرد. أي كلام تاني = null. */
export function ticketIdFrom(text: string | undefined): string | null {
  const first = (text ?? "").split("\n")[0];
  const m = new RegExp(`^(?:${CARD}|${PROMPT}) ([0-9a-f-]{36})$`).exec(first);
  return m && UUID.test(m[1]) ? m[1] : null;
}

export interface AdminUpdate {
  message?: { text?: string; photo?: unknown; reply_to_message?: { text?: string; from?: { id?: number } } };
  callback_query?: { data?: string };
}

export type AdminRoute =
  | { kind: "desk" }
  | { kind: "button"; ticketId: string }
  | { kind: "close"; ticketId: string }
  | { kind: "who"; ticketId: string }
  | { kind: "reply"; ticketId: string; text: string | null }
  | { kind: "flyer" }
  | { kind: "help" }
  | { kind: "ignore" };

/**
 * شات الأدمن: وظايف الأدمن بس. `desk` = /support و/extend وأزرار sx: (الـhandlers بتاعتها)، وكل الباقي
 * بيتحدد هنا. `/support` من غير حساب كـReply على تذكرة، أو زرار si: = `who` (بيانات صاحب التذكرة). أي نص تاني
 * (/start، كود ربط، كلام) = `help`، والباقي (فويس، ملصق) = `ignore`: الاتنين عمرهم ما يوصلوا مسار العميل.
 */
export function adminRoute(update: AdminUpdate, botId: number): AdminRoute {
  const data = update.callback_query?.data;
  if (data !== undefined) {
    if (data.startsWith("sx:")) return { kind: "desk" };
    const m = /^(st|sc|si):(.+)$/.exec(data);
    if (!m || !UUID.test(m[2])) return { kind: "ignore" };
    return { kind: m[1] === "st" ? "button" : m[1] === "si" ? "who" : "close", ticketId: m[2] };
  }
  const msg = update.message;
  if (!msg) return { kind: "ignore" };
  const to = msg.reply_to_message;
  const ticketId = to?.from?.id === botId ? ticketIdFrom(to.text) : null;
  if (ticketId && /^\/support(@\w+)?\s*$/.test(msg.text ?? "")) return { kind: "who", ticketId };
  if (/^\/(support|extend|update)(@\w+)?(\s|$)/.test(msg.text ?? "")) return { kind: "desk" };
  if (ticketId && !(msg.text ?? "").startsWith("/")) return { kind: "reply", ticketId, text: msg.text?.trim() || null };
  return msg.photo ? { kind: "flyer" } : msg.text ? { kind: "help" } : { kind: "ignore" };
}
