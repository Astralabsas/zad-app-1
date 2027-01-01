import { assert, assertEquals } from "jsr:@std/assert";
import { asksForId, asksRename, claimsRename, unbackedWriteClaim } from "./specialists.ts";

const ASK = "اكتب أسامي المطبخ بالتركي وادمج المكرر";

Deno.test("claiming a rename or merge with no tool is caught", () => {
  assert(asksRename(ASK));
  for (const r of ["حولنا كل الأسماء ودمجنا المكرر.", "وحدت الأصناف المكررة.", "تم دمج المكرر", "كل الأسماء اتحولت للتركي.", "غيرنا الأسماء."]) {
    assert(claimsRename(r), r);
    assert(unbackedWriteClaim(ASK, r), r);
  }
});

Deno.test("questions, offers and negations are not claims", () => {
  for (const r of ["تحب أوحد الأسماء؟", "دمجت الأصناف؟", "مادمجتش الأصناف.", "مقدرش أغير الأسماء من هنا.", "مفيش أصناف مكررة اتدمجت.", "لم يتم دمج الأصناف."]) {
    assertEquals(claimsRename(r), false, r);
  }
  assertEquals(asksRename("ضيف لبن"), false);
});

Deno.test("asking the customer for an id is caught", () => {
  for (const r of ["ممكن تديني الـ ID بتاع العملية؟", "محتاج رقم المعاملة.", "ابعتلي معرف العملية.", "محتاج transaction_id عشان ألغيها."]) assert(asksForId(r), r);
  for (const r of ["رقم العملية في رسالة البنك 123.", "قولّي اسمها والمبلغ.", "ممكن تقولي معرفش ليه؟", "كلّم البنك وابعت لهم رقم العملية.", "ابعتلهم رقم العملية من الإيصال."]) assertEquals(asksForId(r), false, r);
  assert(asksForId("ابعت لهم الشكوى. وقولي رقم العملية."));
});

Deno.test("Gulf words for «I saved it» are claims, and a real question before writing is not", () => {
  const said = "معنا ١٨٠٠ ريال للعزيمة";
  for (
    const r of [
      "أبشر، وسجلت لك العزيمة.", "جهزت لك الأغراض بقائمة التسوق.", "بحفظ المواعيد لك الحين وبنبهك عليها. بس عسى الفحص الفني جاهز؟",
    ]
  ) assert(unbackedWriteClaim(said, r), r);
  for (
    const r of [
      "هسجل الميعاد. الساعة كام؟", "قل لي الوقت وبسجل لك الموعد.", "بحط نفسي مكانك، اليوم زحمة.", "تبيني أسجل المصروف؟", "عندك موعد الساعة ٥.",
    ]
  ) assertEquals(unbackedWriteClaim(said, r), false, r);
});

Deno.test("outing change claim with no tool is caught, questions and hedges are not", () => {
  const exam = "شباب توي شفت التوقعات فيه ريح وغبار قوي الصبح بروضة التنهات خلونا نأخر الطلعة للساعة ١٠ الصبح ونروح شعيب الطوقي بدالها";
  assert(unbackedWriteClaim(exam, "أجل نأجلها لعشرة ونغير الوجه لشعيب الطوقي"));

  const egyptian = "خلونا نأخر الخروجة للساعة ٩ الصبح ونروح الحديقة بدل المول";
  assert(unbackedWriteClaim(egyptian, "تمام هنأجلها لتسعة ونغير المكان للحديقة"));

  for (
    const r of [
      "ما عندي طلعة مسجلة عشان أعدّلها، تحب أسجلها؟",
      "تحب نأجلها للساعة ١٠ ونغير المكان؟",
      "ممكن نأجلها لو منيرة وافقت.",
      "مفيش ميعاد اتعدل.",
      "ما قدرت أعدلها دلوقتي.",
    ]
  ) assertEquals(unbackedWriteClaim(exam, r), false, r);
});

Deno.test("سؤال «إزاي» مش طلب كتابة: شرح الرصيد مايتبدلش", () => {
  const reply = "الرصيد 2,879.5 لأن المصاريف اللي اتسجلت الشهر ده اتخصمت من 7000.";
  for (const said of ["إزاي مش 7000 الاف", "ازاى كده", "وازّاي مش 7000"]) {
    assertEquals(unbackedWriteClaim(said, reply), false, said);
  }
});

Deno.test("«I moved them to the shopping list» with no tool is caught", () => {
  const said = "رتبلي خطة المشتريات";
  for (const r of ["نقلتهم لقائمة التسوق.", "تمام، نقلت اللبن والعيش للقايمة التسوق", "ونزلتها لك في قائمة المشتريات", "ضفناهم على قايمة التسوق"]) {
    assert(unbackedWriteClaim(said, r), r);
  }
  for (const r of ["تحب أنقلهم لقائمة التسوق؟", "ما نقلتهم لقائمة التسوق.", "قائمة التسوق فيها لبن وعيش."]) {
    assertEquals(unbackedWriteClaim(said, r), false, r);
  }
});
