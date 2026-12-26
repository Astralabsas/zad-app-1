import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert";
import { fixWeekdays, priceContext, priceQuestion, saidAmounts, withinTime } from "./noGuess.ts";

const BROKE = "التلاجة عطلت من ساعتين، ومعايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١. نعمل إيه؟";
const QUOTE = "الفني قال التصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠";
const ASK = "طب أجيب تلاجة جديدة ولا أصلحها؟ قارنلي";

Deno.test("price questions are recognised with the thing meant", () => {
  const yes: Array<[string, string, string[]?]> = [
    [ASK, "تلاجة"],
    ["أصلحها ولا أجيب واحدة جديدة؟", "تلاجة", [BROKE]],
    ["بكام التلاجة الجديدة دلوقتي؟", "تلاجة"],
    ["كام سعر الغسالة الأوتوماتيك", "غسالة"],
    ["سعر غسالة الأطباق كام", "غسالة أطباق"],
    ["تستاهل أشتري ديب فريزر؟", "ديب فريزر"],
    ["أجيب موبايل جديد ولا أستنى العيد؟", "موبايل"],
    ["ايفون ١٥ بكام", "ايفون 15"],
    ["أغير التكييف ولا أعمل له صيانة؟", "تكييف"],
    ["مقارنة بين تصليح السخان وشراء واحد جديد، أيهم أحسن", "سخان"],
    ["how much is a new fridge?", "fridge"],
    ["Should I repair the washing machine or buy a new one?", "washing machine"],
    ["is it worth it to buy a laptop or wait?", "laptop"],
    ["بكام الكاوتش الجديد", "كاوتش"],
    ["طب والجديدة بكام؟", "تلاجة", [QUOTE, "التلاجة بايظة"]],
    ["buzdolabı ne kadar", "buzdolabı"],
  ];
  for (const [message, item, earlier] of yes) assertEquals(priceQuestion(message, earlier)?.item, item, message);
});

Deno.test("other comparisons and other talk are not price questions", () => {
  const no = [
    "قارنلي مصروف الشهر ده باللي فات",
    "أذاكر الصبح أحسن ولا بالليل؟",
    "أجيب العيال من المدرسة ولا أبعت السواق؟",
    "صرفت كام على التلاجة؟ والضمان لحد إمتى؟",
    "التلاجة عطلت من ساعتين، نعمل إيه؟",
    "اللي في التلاجة أحسن نطبخه النهارده ولا بكرة؟",
    "سعر الدهب النهارده كام",
    "بكام كيلو الطماطم",
    "الفني صلحها ودفعت ١٢٠٠ كاش",
    "مبروك التلاجة الجديدة",
    "مين فينا هيبقى في البيت يستنى الفني؟",
    "قارن بين أكلي وأكل ماما",
    "what is better, rice or pasta?",
    "نشتري لحمة ولا فراخ؟",
    "ضيف سعر جديد للبن",
  ];
  for (const message of no) assertEquals(priceQuestion(message, [BROKE]), null, message);
});

Deno.test("the amounts the customer said come with their words", () => {
  assertEquals(saidAmounts([BROKE, QUOTE, ASK]), ["ومعايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١", "الفني قال التصليح ٣٨٠٠ جنيه", "وأنا معايا ٢٤٠٠"]);
  assertEquals(saidAmounts(["الفني هييجي بين ١٢ و٣ العصر", "عندي امتحان الساعة ١٠"]), []);
  assertEquals(saidAmounts(["I have 2,400 and the repair costs 3,800"]), ["I have 2,400 and the repair costs 3,800"]);
});

Deno.test("the block carries the said amounts and the found price, or says there is none", async () => {
  const found = await priceContext({ message: ASK, earlier: [QUOTE], lookup: () => Promise.resolve('{"price":"9000–15000","currency":"EGP"}') });
  for (const part of ["التصليح ٣٨٠٠", "معايا ٢٤٠٠", "9000–15000", "تلاجة"]) assertStringIncludes(found, part);
  const none = await priceContext({ message: ASK, earlier: [QUOTE], lookup: () => Promise.resolve(null) });
  assertStringIncludes(none, "مفيش سعر موثوق");
  assertEquals(await priceContext({ message: "صباح الخير", earlier: [QUOTE], lookup: () => Promise.reject(new Error("never called")) }), "");
});

Deno.test("a slow or failing search does not hold or break the turn", async () => {
  let release = () => {};
  const slow = new Promise<string>((resolve) => release = () => resolve("9000"));
  const kept: Promise<unknown>[] = [];
  const started = Date.now();
  const block = await priceContext({ message: ASK, earlier: [], lookup: () => slow, ms: 30, keep: (w) => kept.push(w) });
  assert(Date.now() - started < 1000);
  assertStringIncludes(block, "مفيش سعر موثوق");
  release();
  assertEquals(await kept[0], "9000");
  const failed = await priceContext({ message: ASK, earlier: [], lookup: () => { throw new Error("down"); } });
  assertStringIncludes(failed, "مفيش سعر موثوق");
  assertEquals(await withinTime(Promise.reject(new Error("x")), 30), null);
});

Deno.test("a weekday that does not match its date is corrected", () => {
  const today = "2026-12-26";
  const cases: Array<[string, string]> = [
    ["عندك ميعاد فني يوم الأربعاء ٢٨ ديسمبر الساعة ١ الضهر.", "عندك ميعاد فني يوم الإثنين ٢٨ ديسمبر الساعة ١ الضهر."],
    ["يوم الأربعاء الموافق 28/12", "يوم الإثنين الموافق 28/12"],
    ["٢٨ ديسمبر (الأربعاء)", "٢٨ ديسمبر (الإثنين)"],
    ["الأحد ٣١ ديسمبر", "الخميس ٣١ ديسمبر"],
    ["الأحد ١ يناير", "الجمعة ١ يناير"],
    ["السبت ٢٨ فبراير ٢٠٢٧", "الأحد ٢٨ فبراير ٢٠٢٧"],
    ["See you Wednesday, December 28.", "See you Monday, December 28."],
    ["on Friday 31st of December", "on Thursday 31st of December"],
    ["December 28 (Wednesday)", "December 28 (Monday)"],
  ];
  for (const [said, right] of cases) assertEquals(fixWeekdays(said, today), right);
});

Deno.test("a matching weekday, an impossible date and a day without a date stay as written", () => {
  const today = "2026-12-26";
  for (
    const text of [
      "يوم الاتنين ٢٨ ديسمبر", "الخميس ٣١ ديسمبر", "Monday, December 28", "الأربعاء ٣١ فبراير", "يوم الأربعاء الساعة ١",
      "الأحد ٢ العصر", "٢٨ ديسمبر الأحد الجاي", "الأحد ٣ أيام قبل العيد",
    ]
  ) assertEquals(fixWeekdays(text, today), text);
});
