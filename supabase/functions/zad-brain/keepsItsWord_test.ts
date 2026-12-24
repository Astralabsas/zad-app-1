// كلام البوت لازم يطابق اللي اتعمل — الحالات من محادثات الإنتاج في ديسمبر ٢٠٢٦.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { forcedIntentTool } from "./forcedIntent.ts";
import {
  intentToolHints, RELAY_NOT_SENT_REPLY, shouldWidenTools, unbackedRelayClaim, unbackedWriteClaim, WRITE_NOT_DONE_REPLY,
  unbackedReminderClaim, unbackedReminderReply,
} from "./specialists.ts";
import { relayFailureReply } from "./execFamilyRelay.ts";
import { fixedTaskText } from "./shared.ts";

const relay = (m: string, prior = "") => intentToolHints(m, prior).includes("relay_to_partner");
const force = (m: string, prior = "") => forcedIntentTool(m, intentToolHints(m, prior));

Deno.test("طلب رسالة لحد من البيت بيجيب أداة الإرسال", () => {
  for (const m of [
    "ارسل لموني اني عاوز شاي", "ابعت لماما اني هتأخر", "قول لبابا يجيب عيش وهو جاي", "قولي لأحمد إني وصلت",
    "ابعت رسالة لسارة اني في الطريق", "بلغ ماما اني خلصت", "ابعتلها إني هتأخر",
  ]) {
    assert(relay(m), m);
  }
  // «ابعت لأفراد الأسرة» بكل صيغها (شكوى المالك ٢٠/١٢).
  for (const m of [
    "ابعت لأفراد الأسرة إن الغدا الساعة ٥", "ابعتلهم كلهم إن الغدا جاهز", "ابلغ أولادي إن الدرس اتلغى", "خبر العيلة إن السفر بكرة",
    "وصل رسالة لبابا إني في الشغل", "ممكن تبعت لمراتي إني جاي", "عايزك تبعت لأفراد الأسرة رسالة إن فيه اجتماع بالليل",
    "قول لماما تجيب عيش وهي جاية",
  ]) {
    assertEquals(force(m), "relay_to_partner", m);
  }
  for (const m of ["ارسل لموني اني عاوز شاي", "ابعت لماما اني هتأخر", "قول لبابا يجيب عيش وهو جاي"]) {
    assertEquals(force(m), "relay_to_partner", m);
  }
});

Deno.test("كلام لزاد نفسه أو حاجة تانية مش رسالة لحد", () => {
  for (const m of [
    "قول لي صرفت كام", "ابعتلي تقرير الشهر", "قول لو سمحت الساعة كام", "ابعت لوكيشن المحل", "ابعت لينك المنتج",
    "صرفت ٥٠ جنيه قهوة", "فكرني ابعت لاحمد الفلوس بكرة الساعة 9", "قول ليه الرصيد قل", "ابعت للسواق يجيب الولاد",
    "وصل المرتب النهارده", "ممكن تبعت لي تقرير الشهر", "تقول لي صرفت كام", "ايه خبر الطقس النهارده", "هل وصل الطلب لعنواني",
  ]) {
    assert(!relay(m), m);
  }
  assertEquals(force("ابعت لاحمد 500 جنيه بكرة ضروري"), null);
  assertEquals(force("تفتكر اقول لماما ايه؟"), null);
});

Deno.test("«موني» بعد «أبعت الرسالة لمين؟» بيكمّل الإرسال", () => {
  assert(relay("موني", "أكيد، أبعت الرسالة لمين؟"));
  assert(!relay("موني", "صباح الخير"));
});

Deno.test("«بعت لموني» من غير رسالة اتبعتت ادعاء، والسؤال والنفي لأ", () => {
  const ask = "ارسل لموني اني عاوز شاي";
  assert(unbackedRelayClaim(ask, "بعت لموني إنك عاوز شاي 👌"));
  assert(unbackedRelayClaim(ask, "تمام، هبلغها حالاً"));
  assert(unbackedRelayClaim("ايوه", "تمام بعتلها الرسالة"));
  assert(!unbackedRelayClaim(ask, "أقول لموني إيه بالظبط؟"));
  assert(!unbackedRelayClaim(ask, "هقول لموني إيه بالظبط؟"));
  assert(!unbackedRelayClaim(ask, RELAY_NOT_SENT_REPLY));
  assert(!unbackedRelayClaim("صرفت كام؟", "صرفت ٢٠٠ جنيه زي ما قلت لك امبارح."));
  assert(shouldWidenTools("تمام بعتلها الرسالة"));
});

Deno.test("سبب إن الرسالة ماتبعتتش بيتقال للعميل، من غير تعليمات الموديل", () => {
  assert(relayFailureReply("ambiguous: أكتر من واحد (أحمد، سارة) — اسأل العميل يقصد مين، ومتخمّنش.")!.includes("أحمد، سارة"));
  for (const r of ["no_partner: ماعرفتش مين الشريك ده", "capped: وصلت للحد", "العميل مش في عيلة على زاد — الأداة"]) {
    const said = relayFailureReply(r)!;
    assert(said.includes("لسه مااتبعتتش") && !said.includes("العميل"), said);
  }
});

Deno.test("«الشاي خلص» بيجيب أداة المخزن، و«الشغل خلص» لأ", () => {
  assert(intentToolHints("ملحوظه الشاي خلص").includes("consume_item"));
  for (const m of ["الشغل خلص بدري", "الشهر خلص", "الفلوس خلصت", "الدوا خلص"]) {
    assert(!intentToolHints(m).includes("consume_item"), m);
  }
});

Deno.test("«من عيوني، هظبط ميعاد…» وعد من غير تنفيذ؛ والوعد المشروط لأ", () => {
  const m = "مرة كل يوم و دا دوا امي";
  assert(unbackedWriteClaim(m, "من عيوني، هظبط ميعاد دواء والدتك"));
  assert(shouldWidenTools("من عيوني، هظبط ميعاد دواء والدتك"));
  assert(!unbackedWriteClaim(m, "قولّي الساعة وأنا هظبط ميعاد الدوا"));
  assert(!unbackedWriteClaim(m, "هظبط الميعاد الساعة كام؟"));
  assert(!unbackedWriteClaim(m, WRITE_NOT_DONE_REPLY));
  assert(!WRITE_NOT_DONE_REPLY.includes("تاني"));
});

Deno.test("تنبيه البنك نصه ثابت ومن غير العنوان الداخلي", () => {
  assertEquals(fixedTaskText("listener_gap_alert", "[مهم: قراءة رسايل البنك وقفت] افتح زاد."), "افتح زاد.");
  assertEquals(fixedTaskText("goal_review", "[مهم] راجع الهدف"), null);
});

Deno.test("alarm words and short follow-ups reach the reminder tools", () => {
  const prior = "ظبطت المنبه، هصحيك الساعة ١٠";
  for (const [message, before] of [
    ["أظبط المنبه بعد دقيقة", ""],
    ["مرنش بصوت", prior],
    ["بجرس اقصد", prior],
    ["الغي و صحيني 2", prior],
    ["بقولك 2", prior],
    ["الساعة 2", prior],
  ]) assert(intentToolHints(message, before).includes("add_appointment"), message);
  for (const message of ["اكل صحي", "سجلي جرعة الدوا الساعة 8", "صرفت 50 جنيه", "ازيك", "شكرا يا زاد", "عندنا لبن 2"]) {
    assert(!intentToolHints(message, prior).includes("add_appointment"), message);
  }
});

Deno.test("no promise of a ring without a write", () => {
  const prior = "هصحيك الساعة ٢";
  assert(unbackedReminderClaim("مرنش بصوت", "المنبه هيرن بصوت جرس", prior));
  assert(unbackedReminderClaim("بقولك 2", "هصحّيك بعد ساعتين", prior));
  assert(!unbackedReminderClaim("ازيك", "الحمد لله، المنبه مظبوط", ""));
  assert(unbackedReminderReply("مرنش").includes("رسالة صوتية"));
  assert(unbackedReminderReply("بقولك 2").includes("ماسجلتش"));
});
