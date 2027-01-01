// Everyday sentences beside the ones the rules are for: a rule that answers these is worse than no rule. Add here first, then fix.
import { assert, assertEquals } from "jsr:@std/assert@1";
import type { AskRow } from "./execAgentAsk.ts";
import { changedAnswer, matchAnswer, mayChangeAnswer, readNeed, verdictOf } from "./familyQuestion.ts";
import { moreForThem } from "./familyOrders.ts";
import { matterSaid } from "./homeMatter.ts";
import { buySteps, planQuestion } from "./openPlan.ts";
import { asksWhatWasSaid } from "./saidBefore.ts";
import { readShopAsk } from "./shopAsk.ts";

const row = (answer?: string): AskRow => ({
  id: "r", status: answer ? "done" : "delivered", from_user_id: "a", to_user_id: "b", family_id: "f", created_at: new Date().toISOString(),
  payload: { free: true, question: "تقدر تجيب الدوا من الصيدلية بكرة؟", answer, from_alias: "سارة", to_alias: "كريم" },
});

Deno.test("what is left of something else, or there is to eat, is not the plan", () => {
  for (const s of [
    "عندنا إيه ناكله النهارده؟", "عندنا ايه اكل", "عندنا إيه", "عندنا ايه غدا", "عندنا ايه في القايمة", "عندنا إيه خضار", "فاضل إيه من المرتب",
    "فاضل ايه في الميزانية", "ايه اللي فاضل من الدوا", "باقي ايه على العيد", "باقي ايه من اقساط العربية", "وش باقي من الراتب", "شنو باقي من المصروف",
    "خطتنا للسنة الجاية إيه", "ايه الخطة اللي عندكم في الاشتراك", "ايه الخطة المدفوعة", "إيه الخطة يوم الخميس", "عندنا ايه ديون",
  ]) assertEquals(planQuestion(s), null, s);
  for (const s of [
    "ايه الخطه", "وش الخطة اليوم", "شنو الخطة باجر", "ورانا إيه بكرة", "عندنا إيه النهاردة؟", "وش عندنا بكرة", "وين وصلنا؟", "ايه اللي خلص وايه اللي فاضل",
    "وش باقي", "خطة بكرة ايه وفاضل معايا كام",
  ]) assert(planQuestion(s), s);
});

Deno.test("only what was bought this time is ticked off, and only a known thing is added", () => {
  const did = (s: string, open: string[]) => buySteps(s, open).map((x) => `${x.tool === "add_shopping_item" ? "+" : "-"}${x.input.item_name}`);
  for (const s of [
    "لو جبت لبن هعمل كيك", "لما جبت لبن امبارح طلع بايظ", "ياريتني جبت لبن", "كنت جبت لبن قبل كده", "نسيت جبت لبن ولا لا", "جبت كل حاجة غير اللبن",
    "جبت زبادي بدل لبن", "هالة قالت جبت لبن",
  ]) assertEquals(did(s, ["لبن"]), [], s);
  assertEquals(did("جبت لبن وعيش", ["لبن", "عيش"]).sort(), ["-عيش", "-لبن"]);
  assertEquals(did("جبت لبن ومالقيتش عيش", ["لبن", "عيش"]), ["-لبن"]);
  assertEquals(did("روحت الصيدلية وجبت دوا ماما", ["دوا", "دوا ماما"]), ["-دوا ماما"]);
  assertEquals(did("لسه ماجبتش لبن وعيش", []), ["+لبن", "+عيش"]);
  // The list is the whole home's: what a medicine is for stays with who said it.
  for (const s of ["لسه ماجبتش عيال", "لسه ما اشتريناش العربية", "لسه ماجبتش دوا الاكتئاب", "لسه ماجبتش حبوب منع الحمل"]) assertEquals(did(s, []), [], s);
});

Deno.test("talk about the thing itself never reaches the relative who asked", () => {
  for (const s of ["الدوا ده ينفع للحامل", "الدوا مش موجود في المخزن", "الصيدلية قفلت"]) assertEquals(matchAnswer(s, [row()]), null, s);
  const changes = (s: string, before: string) => mayChangeAnswer(s) && changedAnswer(s, [row(before)], "") !== null;
  for (const s of ["مش هقدر انام من القلق", "مش قادر اصرف اكتر من كده", "مش فاضي للرياضة", "مش هقدر اكمل الدايت", "الدوا مش موجود في المخزن"]) {
    assertEquals(changes(s, "أيوه أقدر"), false, s);
  }
  assert(changes("طلع عندي امتحان ومش هقدر اجيب الدوا", "أيوه أقدر"));
  assertEquals(verdictOf("عندي امتحان ومش هقدر"), "no");
});

Deno.test("«و…» right after a question to somebody: only one more thing for them is sent to them", () => {
  const her = "سألت هالة: «تقدري تجيبي العيال؟». هقولك أول ما يوصل رد.", him = "سألت كريم: «تقدر تجيب عيش؟». هقولك أول ما يوصل رد.";
  for (const [said, last] of [["وتعمل الغدا", her], ["و تعمل شاي كمان", her], ["ويودي تيتة الدكتور", him]]) assert(moreForThem(said, last), said);
  for (
    const said of [
      "وتضيف لبن للقايمة", "وتبعتلي التقرير", "وتلغي الاشتراك", "وتقدر تفكرني بكرة", "وتشوف معايا كام", "وتعمل إيه لو ماردتش", "وترد عليا امتى", "وتسجل ٥٠ جنيه قهوة",
      "وتجيب لبن وفكرني بكرة", "وصرفت ٥٠ قهوة", "والغدا جاهز", "تمام", "ويجيب عيش",
    ]
  ) assertEquals(moreForThem(said, her), null, said);
  for (const last of ["", "تمام، سجلت ٥٠ جنيه.", `${her}\n${him}`, "ماما عندها ميعاد بكرة."]) assertEquals(moreForThem("وتعمل الغدا", last), null, last);
});

Deno.test("help with the budget, a need that passed, and what is cut every day", () => {
  for (const s of ["كنت محتاجة حد يوصلني امبارح", "محتاج حد يساعدني افهم الميزانية"]) assertEquals(readNeed(s, "سارة"), null, s);
  for (const s of ["المية بتتقطع كل يوم", "النت بيتقطع كل شوية", "المية بتتقطع كل يوم وبكرة زيه"]) assertEquals(matterSaid(s), [], s);
  assertEquals(matterSaid("الماي بتنقطع باجر").map((m) => m.state), ["due"]);
  for (const s of ["الماي مقطوعة", "الماي انقطع"]) assertEquals(matterSaid(s).map((m) => m.state), ["cut"], s);
});

Deno.test("shortages at work, a laundry basket, a trip and a study plan are not the shopping report", () => {
  for (const s of [
    "النواقص في الشغل كتير", "قولي النواقص في المشروع", "حدد الناقص في الورق", "هات سلة الغسيل", "هات السلة الغسيل من البلكونة",
    "عايز سلة للغسيل", "خطة للمذاكرة", "اعملي خطة للسفر", "حدد الأماكن اللي نسافرلها", "الأماكن اللي أزورها في أسوان",
    "خطة البيت الجديد في الشقة", "ضيف لبن للستة الطلبات", "الليستة دي بتاعة الامتحانات", "الطلبات في الشغل زادت",
    "تقرير مشتريات الشهر اللي فات", "تقرير بالحاجات اللي اشتريتها الشهر ده", "تقرير المصاريف", "كشف الدكتور بكام",
    "احتياجات المشروع كتير", "احتياجات البيت كتير أوي", "مشوار السوق كان متعب", "إيه اللي هيخلص الأول العيد ولا الشهر",
    "ممكن تضيف لبن للستة النواقص؟", "ممكن تشيل اللبن من قائمة الطلبات؟", "ممكن تحذف البيض من السلة؟",
    "ابعت قائمة الطلبات لزوجي", "خطة البيت للتنظيف", "عايز أجيب كشف حساب من البنك",
    "لازم أجيب تقرير التحاليل من المعمل", "إيه المحلات اللي أشتري منها قهوة كويسة؟",
    "تسوّقت مقاضي الأسبوع اليوم", "ممكن تسجّل مقاضي الأسبوع؟",
  ]) assertEquals(readShopAsk(s), null, s);
});

Deno.test("everyday agreements and casual mentions are not recall questions", () => {
  for (const s of [
    "اتفقنا خلاص نشتري الغسالة",
    "إحنا متفقين على الخطة",
    "اتفقنا مع السباك يجي بكرة",
    "لسه ما اتفقناش على الميعاد",
    "تكلمنا مع المدرسة النهاردة",
    "قلتلك ضيف لبن",
    "اتفقنا نطلب بيتزا بالليل",
    "متفقين على المبلغ ده",
  ]) {
    assertEquals(asksWhatWasSaid(s), false, s);
  }
  assert(asksWhatWasSaid("إحنا اتفقنا على إيه في موضوع السفر؟"));
});

Deno.test("everyday sentences are not an answer to «حصل؟»", async () => {
  const { answerOf } = await import("./askHappened.ts");
  for (const s of ["ما قدرتش اتصل بيه امبارح بس هكلمه النهارده", "ماعرفتش اقفل الباب", "عملت جزء من الشغل وكملت بالليل", "اشتريت لبن وعيش وجبنة وبيض بس الجو حر", "لسه في الشغل", "ما لقيتش المفتاح", "جبت نصها وبكرة اجيب الباقي"]) {
    assertEquals(answerOf(s), null, s);
  }
});
