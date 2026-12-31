// What a guard says in place of the model when the model claimed something that did not happen. The Egyptian sentences live beside
// their guards; a Gulf customer reads a whole sentence of their own, because swapping words one by one left «للحين ماسجلتش».
import { CONFLICT_REPLY } from "../_shared/rememberOutcome.ts";
import { CANCEL_WHAT, NOT_RUNG } from "./alarmTalk.ts";
import { NO_SURE_LINK } from "./dealLink.ts";
import { SCAM_REPLY, TRANSFER_NOT_DONE_REPLY } from "./moneySafety.ts";
import {
  BILL_NO_AMOUNT_REPLY, DELETE_NOT_DONE_REPLY, LIMIT_NOT_CHANGED_REPLY, NAME_AND_AMOUNT_REPLY, NOTHING_SENT_REPLY, RELAY_NOT_SENT_REPLY, RENAME_NOT_DONE_REPLY,
  SNAPSHOT_REFUSAL_REPLY, unbackedReminderReply, WRITE_NOT_DONE_REPLY,
} from "./specialists.ts";
import { FACT_NOT_SAVED_REPLY } from "./toldFact.ts";

/** [Egyptian, Gulf] */
export const GUARD_REPLIES: ReadonlyArray<readonly [string, string]> = [
  [unbackedReminderReply(""), "للحين **ما سجلت** هالتذكير. قل لي الوقت بالضبط (مثلاً «ذكّرني الساعة ٧:٣٠» أو «بعد ١٠ دقايق»، وإذا تبيه يتكرر «وبعدها كل ساعة») وأنا أسجله وأذكّرك بوقته."],
  [unbackedReminderReply("مرنش"), "التذكير من هنا يوصلك رسالة ورسالة صوتية، مو جرس منبه. عشان يرن المنبه افتح زاد على الجوال واسمح بالإشعارات. وإذا تبيني أسجل تذكير ثاني قل لي الساعة بالضبط."],
  [NOT_RUNG, "المنبه نفسه ما قدرت أشغّله على جوالك: توصلك رسالة وصوت بالوقت، وإذا تبي جرس اضبطه من ساعة الجوال."],
  [CANCEL_WHAT, "وش ألغي بالضبط؟ قل لي اسمه وأنا ألغيه."],
  [NO_SURE_LINK, "ما كتبت روابط لأني مو متأكد منها. ابحث بالاسم أضمن."],
  [LIMIT_NOT_CHANGED_REPLY, "للحين **ما غيّرت** الميزانية، وما صار أي تعديل. قل لي الرقم اللي تبيه (مثلاً «خل ميزانية الشهر ٩٠٠٠») وأنا أعدّلها."],
  [NOTHING_SENT_REPLY, "ما أرسلت شي لأحد. إذا تبيني أسأل أحد من البيت قل لي مين، ووش أسأله."],
  [RELAY_NOT_SENT_REPLY, "الرسالة **للحين ما انرسلت**. قل لي اسم الشخص مثل ما هو في العيلة على زاد، ونص الرسالة، وأنا أوصّلها."],
  [CONFLICT_REPLY, "عندي ملاحظة قديمة قريبة منها ومختلفة. أي وحدة الصح؟"],
  [RENAME_NOT_DONE_REPLY, "للحين **ما غيّرت** شي: ما أقدر أغيّر أسماء أغراض المطبخ من هنا. إذا تحب، أمسح الغرض وأضيفه بالاسم الجديد."],
  [FACT_NOT_SAVED_REPLY, "للحين ما حفظتها، قلها لي مرة ثانية."],
  [WRITE_NOT_DONE_REPLY, "للحين **ما سويت** هالشي، وما تغيّر شي. وش تبيني أسوي بالضبط: أحطه في قائمة المشتريات، ولا أذكّرك فيه، ولا أكتبه في الصيدلية؟"],
  [BILL_NO_AMOUNT_REPLY, "للحين **ما سجّلت** هالفاتورة. قل لي المبلغ كم عشان أسجّلها في الالتزامات، أو قل لي «ذكّرني فيها» لو تبي تذكير بموعدها بس."],
  [DELETE_NOT_DONE_REPLY, "للحين **ما شلته**، واللي صار هو اللي تحت بس. قل لي «امسحه» وأنا أشيله نهائي."],
  [TRANSFER_NOT_DONE_REPLY, "أنا **ما أحوّل** فلوس بين المحافظ أو الحسابات، وما انتقلت أي فلوس. التحويل يصير من تطبيق المحفظة أو البنك نفسه، وإذا سويته قل لي المبلغ وأنا أسجله."],
  [SCAM_REPLY, "انتبه: هذي رسالة **نصب** معروفة. ما فيه جايزة حقيقية تطلب رسوم أول. **لا ترسل** ولا فلس، ولا تضغط على أي رابط، ولا تعطي أحد رمز وصلك. امسح الرسالة واحظر الرقم."],
  [SNAPSHOT_REFUSAL_REPLY, "هذا ملخص داخلي أقرا منه معلومات بيتك، وما أطلّعه مثل ما هو. قل لي وش تبي تعرف منه (الباقي من الميزانية، آخر مصاريفك، المخزن) وأنا أقوله لك بكلام واضح."],
  [NAME_AND_AMOUNT_REPLY, "قل لي اسمها والمبلغ، وأنا ألقاها."],
];

/** The guard sentence inside [reply] in the customer's own words. The receipts around it stay. */
export async function guardReply(reply: string, gulf: () => Promise<boolean>): Promise<string> {
  const said = GUARD_REPLIES.find(([egyptian]) => reply.includes(egyptian));
  return said && await gulf() ? reply.replace(said[0], said[1]) : reply;
}
