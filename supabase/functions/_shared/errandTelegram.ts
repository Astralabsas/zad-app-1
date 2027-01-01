// كيبورد الطلبات للعيلة - بدون أي I/O
// كل حاجة هنا نقيّة (pure)
import { parseAmountEgp } from "./arabicAmount.ts";

export type ErrandRole = "runner" | "asker" | "approver";

export type ErrandStatus =
  | "pending"
  | "delivered"
  | "accepted"
  | "declined"
  | "expired"
  | "awaiting_approval"
  | "approval_declined"
  | "alt_proposed"
  | "alt_accepted"
  | "unavailable"
  | "done";

export type ErrandCallback =
  | { id: string; action: "accept"; accept: true }
  | { id: string; action: "decline"; accept: false }
  | { id: string; action: "bought" }
  | { id: string; action: "bought_own" }
  | { id: string; action: "bought_house" }
  | { id: string; action: "unavailable" }
  | { id: string; action: "alt_accept"; ok: true }
  | { id: string; action: "alt_refuse"; ok: false }
  | { id: string; action: "approve"; ok: true }
  | { id: string; action: "approve_decline"; ok: false };

export interface ErrandInlineKeyboard {
  inline_keyboard: { text: string; callback_data: string }[][];
}

// نصوص زراير وردود الطلبات على تليجرام — نفس كلمات التطبيق (app_ar.arb).
export const ERRAND_WORDS = {
  accept: "هعملها",
  decline: "مش هقدر",
  bought: "جبته",
  unavailable: "مش لاقيه",
  own: "من جيبي",
  house: "من فلوس البيت",
  altYes: "ماشي",
  altNo: "لأ",
  approve: "موافق",
  reject: "لأ",
  askPaidFrom: "دفعت منين؟",
  askAmount: "اكتب المبلغ (مثلاً 45):",
  askAlt: "لقيت بديل؟ اكتبه، أو اكتب «مفيش»:",
  done: "اتجاب ✓",
  awaitApproval: "مستني موافقة على فلوس البيت",
  approvalDeclined: "فلوس البيت اترفضت، ادفع من جيبك",
  altAccepted: "وافق على البديل، هيجيبه",
  unavailableStatus: "مش موجود",
  alreadyClosed: "الطلب ده اتقفل قبل كده.",
  notFound: "مرفوض: مفيش طلب ليك بالرقم ده.",
  approveAsk: (who: string, amount: number | string) =>
    `${who} هيدفع ${amount} من فلوس البيت`,
  reasonText: (reason?: string): string => {
    switch (reason) {
      case "no_house_money_holder":
        return "مفيش حد مسؤول عن فلوس البيت، ادفع من جيبك";
      case "not_accepted":
        return "الطلب مش في مرحلة تسمح بكده دلوقتي";
      case "minor":
        return "ده مش متاح للأطفال";
      case "store_down":
      case "purchase_failed":
        return "الشرا ماكملش، مفيش حاجة اتخصمت، جرّب تاني";
      case "invalid_input":
        return "البيانات مش مظبوطة، راجعها";
      case "not_found":
        return "الطلب مابقاش موجود";
      default:
        return "ماحصلش، جرّب تاني";
    }
  },
} as const;

const enc = new TextEncoder();

function assertValidErrandId(id: string): void {
  if (id.length === 0) {
    throw new Error("id فاضي");
  }
  // حد تيليجرام 64 بايت — نتحقق بأطول كود (حرفين).
  if (enc.encode(`er:${id}:xx`).length > 64) {
    throw new Error("callback_data أكبر من 64 بايت");
  }
}

function checkedData(id: string, code: string): string {
  const data = `er:${id}:${code}`;
  if (enc.encode(data).length > 64) {
    throw new Error("callback_data أكبر من 64 بايت");
  }
  return data;
}

// كيبورد إينلاين حسب حالة الطلب ودور الشخص. لو state غايبة: هعملها / مش هقدر.
export function errandKeyboard(
  id: string,
  state: { status: string; role: ErrandRole } = {
    status: "delivered",
    role: "runner",
  },
): ErrandInlineKeyboard {
  assertValidErrandId(id);

  if (state.role === "runner") {
    if (state.status === "pending" || state.status === "delivered") {
      return {
        inline_keyboard: [[
          { text: ERRAND_WORDS.accept, callback_data: checkedData(id, "a") },
          { text: ERRAND_WORDS.decline, callback_data: checkedData(id, "d") },
        ]],
      };
    }
    if (state.status === "accepted") {
      return {
        inline_keyboard: [[
          { text: ERRAND_WORDS.bought, callback_data: checkedData(id, "b") },
          {
            text: ERRAND_WORDS.unavailable,
            callback_data: checkedData(id, "u"),
          },
        ]],
      };
    }
    if (
      state.status === "alt_accepted" || state.status === "approval_declined"
    ) {
      return {
        inline_keyboard: [[
          { text: ERRAND_WORDS.bought, callback_data: checkedData(id, "b") },
        ]],
      };
    }
    return { inline_keyboard: [] };
  }

  if (state.role === "asker") {
    if (state.status === "alt_proposed") {
      return {
        inline_keyboard: [[
          { text: ERRAND_WORDS.altYes, callback_data: checkedData(id, "ly") },
          { text: ERRAND_WORDS.altNo, callback_data: checkedData(id, "ln") },
        ]],
      };
    }
    return { inline_keyboard: [] };
  }

  if (state.role === "approver") {
    if (state.status === "awaiting_approval") {
      return {
        inline_keyboard: [[
          { text: ERRAND_WORDS.approve, callback_data: checkedData(id, "py") },
          { text: ERRAND_WORDS.reject, callback_data: checkedData(id, "pn") },
        ]],
      };
    }
    return { inline_keyboard: [] };
  }

  return { inline_keyboard: [] };
}

// كيبورد اختيار مصدر الدفع بعد «جبته»: من جيبي / من فلوس البيت.
export function errandPaidFromKeyboard(
  id: string,
  allowHouse = true,
): ErrandInlineKeyboard {
  assertValidErrandId(id);
  const row: { text: string; callback_data: string }[] = [
    { text: ERRAND_WORDS.own, callback_data: checkedData(id, "bo") },
  ];
  if (allowHouse) {
    row.push({
      text: ERRAND_WORDS.house,
      callback_data: checkedData(id, "bh"),
    });
  }
  return { inline_keyboard: [row] };
}

// نحلل الـ callback_data اللي جاي من تيليجرام: er:<id>:<code> وإلا null.
export function parseErrandCallback(data: string): ErrandCallback | null {
  const m = /^er:([^:]+):(a|d|b|bo|bh|u|ly|ln|py|pn)$/.exec(data);
  if (!m) return null;
  const id = m[1];
  switch (m[2]) {
    case "a":
      return { id, action: "accept", accept: true };
    case "d":
      return { id, action: "decline", accept: false };
    case "b":
      return { id, action: "bought" };
    case "bo":
      return { id, action: "bought_own" };
    case "bh":
      return { id, action: "bought_house" };
    case "u":
      return { id, action: "unavailable" };
    case "ly":
      return { id, action: "alt_accept", ok: true };
    case "ln":
      return { id, action: "alt_refuse", ok: false };
    case "py":
      return { id, action: "approve", ok: true };
    case "pn":
      return { id, action: "approve_decline", ok: false };
    default:
      return null;
  }
}

// قراءة مبلغ من رد العميل بعد «اكتب المبلغ»: أرقام (عربي أو لاتيني) وكلمة عملة اختيارية بس، أي كلام تاني null.
export function parseErrandAmount(text: string): number | null {
  const m = /^([\d٠-٩]+(?:[.,٫][\d٠-٩]+)?)\s*(?:جنيه|جنية|ج|جم|ريال|درهم|دينار|egp|le|sar|aed|kwd)?$/i.exec(text.trim());
  if (!m) return null;
  const n = parseAmountEgp(m[1]);
  if (n === null || !Number.isFinite(n) || n <= 0 || n > 1_000_000) return null;
  return n;
}

// البديل بعد «مش لاقيه»: «مفيش» = null (مفيش بديل)، نص قصير = البديل، غير كده undefined (نسأل تاني).
export function parseErrandAlt(text: string): string | null | undefined {
  const t = text.trim();
  if (t.length === 0 || t.length > 60) return undefined;
  return /^(?:مفيش|مافيش|ما فيش|مفيش بديل|none)$/i.test(t) ? null : t;
}

// لو الرد على رسالة السؤال نفسها (reply_to) ناخد صفها، وإلا أحدث صف (الصفوف مرتبة الأحدث أولاً).
export function pickErrandPending<T extends { input: Record<string, unknown> }>(rows: T[], replyToMessageId?: number): T | null {
  return (replyToMessageId !== undefined && rows.find((r) => r.input.prompt_message_id === replyToMessageId)) || rows[0] || null;
}

const FAIL_REPLIES: string[] = [undefined, "no_house_money_holder", "not_accepted", "minor", "store_down", "invalid_input", "not_found"]
  .map((r) => ERRAND_WORDS.reasonText(r));

// رد فشل (رفض أو سبب من reasonText) مش نجاح ولا «اتقفل قبل كده».
export function isErrandFailure(reply: string): boolean {
  return reply.startsWith("مرفوض") || FAIL_REPLIES.includes(reply);
}

// رد إلغاء قصير أثناء سؤال المبلغ.
export function isErrandCancelReply(text: string): boolean {
  return /^(?:إلغاء|الغاء|الغي|لأ|لا|مش دلوقتي|cancel)$/i.test(text.trim());
}
