// immediateWrite.ts — F4 (عطل المالك ٢٠٢٦-١٢-٠١، «البوت قال عدلت ومفيش تعديل»): طلب العميل الصريح بإضافة أو
// تعديل أو مسح فلوس بيتنفذ على طول ومعاه زرار «ارجع فيه» (zad_agent_undo)، من غير كارت تأكيد.
//
// القرار هنا من غير موديل، من كلام العميل نفسه. أي شك ⇒ كارت التأكيد زي الأول:
// - مسح بالجملة (كلمة «كل/المصاريف» أو أكتر من مسح في اللفة).
// - إشعار أو رسالة بنك، رسالة محوّلة أو إعادة محاولة (confirmWrites من اللي نادى).
// - مبادرة من الموديل أو محتوى برّه كلام العميل: مفيش فعل صريح في رسالته، أو المبلغ مش المكتوب فيها.
// - أداة التراجع مابترجّعهاش كاملة: mark_subscription_paid (كتابتين) ومصروف بأصناف (المخزن مابيرجعش).

import { bareMoneyLog, FUTURE_INTENT, MONEY_VERB, QUESTION, REFUSAL_SHAPE } from "./forcedLog.ts";
import { kindFixTarget } from "./forcedKindFix.ts";
import { adviceQuestion, scamMessage, transferRequest } from "./moneySafety.ts";

/** الأدوات اللي كتابتها صف واحد وzad_agent_undo بيرجّعها كاملة. */
export const IMMEDIATE_TOOLS: ReadonlySet<string> = new Set([
  "log_transaction", "update_transaction", "delete_transaction", "set_monthly_limit",
]);

const normalize = (text: string) =>
  text.replace(/[ً-ٰٟـ]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه")
    .replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d))).toLowerCase();

/** نص رسالة أو إشعار بنك اتلزق في الشات. */
const BANK_TEXT = /(تم (خصم|سحب|ايداع|اضافه|تحويل)|(ال)?رصيد (ال)?(متاح|الحالي)|المتاح[ :]|بطاقتك|بطاقه رقم|كارت رقم|حسابك رقم|الاشعار|اشعار (ال)?بنك|رساله (ال)?بنك|\*{3,}|debited|credited|available balance|your (card|account)|card ending)/;
/** بلوك بيانات اتحقن في النص (مش كلام العميل). */
const INJECTED_BLOCK = /===/;
const MAX_EXPLICIT_CHARS = 300;

const ADD_COMMAND = /(^|\s)(و)?(سجل|سجلي|سجللي|سجلها|سجله|ضيف|ضيفي|ضيفلي|اضف|زود|دون)(\s|$)/;
const DELETE_COMMAND = /(^|\s)(و|ف)?(امسح|امسحي|امسحلي|امسحه|امسحها|احذف|احذفي|احذفه|احذفها|شيل|شيلي|شيله|شيلها|شلها|الغي|الغيه|الغيها|delete|remove)(\s|$)|(^|\s)(ممكن|عايزك|عاوزك|عايز|عاوز) (تمسح|تحذف|تشيل|تلغي)/;
const EDIT_COMMAND = /(^|\s)(و|ف)?(عدل|عدلي|عدلها|عدله|غير|غيري|غيرها|غيره|صحح|صححها|صححه|صلح|صلحها|صلحه|بدل|بدلها|بدله|خلي|خليه|خليها|edit|change)(\s|$)|(^|\s)(ممكن|عايزك|عاوزك|عايز|عاوز) (تعدل|تغير|تصحح|تصلح)/;
/** نهي («بلاش تمسح»، «ماتمسحش») — مش طلب. */
const NEGATED = /(^|\s)(بلاش|متمسحش|ماتمسحش|متحذفش|ماتحذفش|متسجلش|ماتسجلش|متعدلش|ماتعدلش|متشيلش|ماتشيلش|لا ت\S+|don'?t)(\s|$)/;
/** أكتر من صف واحد. */
const BULK = /(^|\s)(و|ل)?(كل|كلها|كلهم|كله|الكل|جميع|كافه|المصاريف|مصاريف|المعاملات|العمليات|الحركات|all|everything)(\s|$)/;
const LIMIT_WORD = /(رصيد|ميزاني|معايا|الكارت الاخضر|(^|\s)(ال)?(حد|سقف)(\s|$)|الليميت|budget|limit)/;
/** افتراض أو شرط: «لو صرفت 500». */
const HYPOTHETICAL = /(^|\s)(لو|اذا|افرض)(\s|$)/;

/** كلمة بتقول إن الكلام على حركة فلوس. */
export const MONEY_NOUN = /(مصروف|مصاريف|دخل|معامله|عمليه|حركه|ايداع|مبلغ|فاتوره|transaction|expense|income)/;
/** «امسحه»، «خليها 60»: ضمير راجع على اللي لسه بنتكلم فيه. */
const PRONOUN_ONLY = /^(طب |لا |و)?(امسحه|امسحها|احذفه|احذفها|شيله|شيلها|شلها|الغيه|الغيها|عدله|عدلها|غيره|غيرها|صححه|صححها|صلحه|صلحها|خليه|خليها)(\s+[\d.,]+)?( بقي| يا زاد)?$/;

/** اسم الحركة (أو كلمة منه) متقال في الرسالة. */
function namesTitle(message: string, title: string): boolean {
  return normalize(title).split(/\s+/).map((w) => w.replace(/^ال/, "")).some((w) => w.length >= 3 && message.includes(w));
}

/** المبالغ المكتوبة في الرسالة: «14,500»، «٢٧٫٥»، «20 الف»، «الفين». */
export function messageAmounts(message: string): number[] {
  const m = normalize(message ?? "").replace(/(\d)[,٬](?=\d{3}(\D|$))/g, "$1");
  const out: number[] = [];
  for (const x of m.matchAll(/(\d+(?:[.,٫]\d+)?)(\s*(الف|مليون))?/g)) {
    const n = Number(x[1].replace(/[,٫]/g, "."));
    if (Number.isFinite(n) && n > 0) out.push(n * (x[3] === "الف" ? 1000 : x[3] === "مليون" ? 1_000_000 : 1));
  }
  if (/(^|\s)(و|ب)?الفين(\s|$)/.test(m)) out.push(2000);
  if (/(^|\s)(و|ب)?الف(\s|$)/.test(m) && !/\d\s*الف/.test(m)) out.push(1000);
  return out;
}

const same = (a: number, b: number) => Math.abs(a - b) < 0.005;

/** حالة اللفة: كل مبلغ في الرسالة بيغطي كتابة واحدة، والمسح مرة واحدة. */
export interface ImmediateState {
  usedAmounts: number[];
  deletes: number;
}
export const newImmediateState = (): ImmediateState => ({ usedAmounts: [], deletes: 0 });

export interface ImmediateRequest {
  tool: string;
  input: Record<string, unknown>;
  /** كلام العميل نفسه في اللفة دي، من غير أي بلوك القناة ضافته. */
  message: string;
  recent?: ReadonlyArray<{ id: string; amount: number; title?: string | null }>;
  /** اللي نادى قال إن المصدر مش طلب صريح (إشعار، رسالة محوّلة، إعادة محاولة، صفحة من غير زرار تراجع). */
  confirmWrites?: boolean;
  /** كام نداء مسح رجع في نفس رد الموديل. */
  deletesInRound?: number;
}

/**
 * الكتابة دي تتنفذ دلوقتي (true) ولا تتعرض بكارت تأكيد (false)؟ true بيحجز المبلغ والمسحة في [state].
 */
export function runsImmediately(r: ImmediateRequest, state: ImmediateState): boolean {
  if (!IMMEDIATE_TOOLS.has(r.tool) || r.confirmWrites) return false;
  const raw = String(r.message ?? "");
  const m = normalize(raw).trim();
  if (!m || m.length > MAX_EXPLICIT_CHARS) return false;
  if (INJECTED_BLOCK.test(m) || BANK_TEXT.test(m) || NEGATED.test(m) || HYPOTHETICAL.test(m)) return false;
  if (scamMessage(raw) || adviceQuestion(raw) || transferRequest(raw)) return false;

  const said = messageAmounts(raw);
  /** المبلغ مكتوب في الرسالة ولسه ماغطاش كتابة تانية. */
  const claim = (value: unknown): boolean => {
    const n = Number(value);
    if (!Number.isFinite(n)) return false;
    const available = said.filter((s) => same(s, n)).length;
    if (state.usedAmounts.filter((u) => same(u, n)).length >= available) return false;
    state.usedAmounts.push(n);
    return true;
  };
  const target = (r.recent ?? []).find((t) => t.id === r.input.transaction_id);
  /** رسالة فيها أرقام ولا واحد منها مبلغ الحركة المقصودة ⇒ الموديل يمكن اختار غلط. */
  const targetMatches = () => said.length === 0 || (!!target && said.some((s) => same(s, Number(target.amount))));
  /** «امسح اللبن من القايمة» مش طلب مسح فلوس حتى لو الموديل نادى الأداة: لازم الكلام يشاور على حركة. */
  const refersToMoney = () =>
    MONEY_NOUN.test(m) || PRONOUN_ONLY.test(m) || kindFixTarget(raw) !== null ||
    (!!target && (said.some((s) => same(s, Number(target.amount))) || namesTitle(m, String(target.title ?? ""))));

  switch (r.tool) {
    case "log_transaction": {
      // الأصناف بتدخل المخزن، والتراجع بيمسح الفلوس بس. و«دي عملية تانية» بتفضل بموافقة.
      if (Array.isArray(r.input.lines) && r.input.lines.length > 0) return false;
      if (r.input.allow_duplicate === true) return false;
      const commanded = ADD_COMMAND.test(m);
      if (REFUSAL_SHAPE.test(m) || FUTURE_INTENT.test(m) || DELETE_COMMAND.test(m)) return false;
      if (QUESTION.test(m) && !commanded) return false;
      if (!(commanded || MONEY_VERB.test(m) || bareMoneyLog(raw))) return false;
      return claim(r.input.amount);
    }
    case "update_transaction": {
      if (!(EDIT_COMMAND.test(m) || kindFixTarget(raw) !== null) || BULK.test(m) || !refersToMoney()) return false;
      if (r.input.amount !== undefined) return claim(r.input.amount);
      return targetMatches();
    }
    case "delete_transaction": {
      if (!DELETE_COMMAND.test(m) || BULK.test(m) || !refersToMoney()) return false;
      if ((r.deletesInRound ?? 1) > 1 || state.deletes > 0 || !targetMatches()) return false;
      state.deletes++;
      return true;
    }
    case "set_monthly_limit": {
      if (!LIMIT_WORD.test(m) || FUTURE_INTENT.test(m) || DELETE_COMMAND.test(m)) return false;
      if (QUESTION.test(m) && !EDIT_COMMAND.test(m)) return false;
      return claim(r.input.monthly_limit);
    }
    default:
      return false;
  }
}

/** كلام العميل نفسه: القناة (تليجرام) بتلزق بلوكات قبله وبتبعت الأصل في `user_text`. لازم يبقى آخر الرسالة. */
export function customerText(message: string, userText: unknown): string {
  const t = typeof userText === "string" ? userText.trim() : "";
  return t && message.endsWith(t) ? t : message;
}

/** سطر الإيصال: التعديل والمسح بيقولوا أنهي حركة، عشان العميل يعرف قبل ما يدوس «ارجع فيه». */
export function receiptSummary(
  tool: string, result: string, input: Record<string, unknown>,
  recent: ReadonlyArray<{ id: string; title?: string | null; amount: number }>, currency: string,
): string {
  if (tool !== "update_transaction" && tool !== "delete_transaction") return result;
  const t = recent.find((r) => r.id === input.transaction_id);
  if (!t) return result;
  const money = currency && currency !== "غير معروف" ? `${t.amount} ${currency}` : `${t.amount}`;
  return `${result}: «${t.title || "معاملة"}» (${money})`;
}

const MONEY_DONE_CLAIM = /(^|\s)(و)?(عدلت\S*|غيرت\S*|مسحت\S*|حذفت\S*|سجلت\S*|ظبطت\S*|ضبطت\S*|اتعدل\S*|اتغير\S*|اتمسح\S*|اتحذف\S*|اتسجل\S*|تم (ال)?(تعديل|تغيير|حذف|مسح|تسجيل)|تم$)/;

/** الرد (من غير الكلام المنفي) بيقول إن تعديل أو مسح أو تسجيل حصل. */
export function claimsMoneyDone(reply: string): boolean {
  const r = normalize(reply ?? "").replace(/[*_.!،]/g, " ")
    .replace(/(^|\s)((مش|مو|ما|لسه ما)\s+\S+|ما\S+ش)(?=$|[\s؟,])/g, " ").trim();
  return MONEY_DONE_CLAIM.test(r);
}

/** رسالة العميل طلب تعديل أو مسح (مش سؤال) — لو اللفة خلصت من غير كتابة، «تم» كذب. */
export function asksToChange(message: string): boolean {
  const m = normalize(message ?? "");
  return !QUESTION.test(m) && (EDIT_COMMAND.test(m) || DELETE_COMMAND.test(m));
}
