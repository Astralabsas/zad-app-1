import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert";
import { inDialect } from "../_shared/gulfWording.ts";
import { moneyAmounts } from "../_shared/or/numberGuard.ts";
import { guardMoney, NO_PRICE_REPLY } from "./engineGuard.ts";
import { fixWeekdays, priceContext, priceQuestion, saidAmounts, saidLastDay, withinTime } from "./noGuess.ts";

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

const INVENTED = [
  "**تصليحها**",
  "- **مصاريف**: لو العطل بسيط ممكن تصرف من ٥٠ لـ ٣٠٠ جنيه.",
  "- **وقت**: الفني معاه ميعاد يوم ٢٨ ديسمبر.",
  "**شراء تلاجة جديدة**",
  "- **مصاريف**: سعر تلاجة جديدة بيتراوح من ٣٠٠٠ لـ ١٠٠٠٠ جنيه حسب السعة.",
  "قولي إيه رأيك.",
].join("\n");
const SOURCES = { own: [QUOTE, ASK], data: ['{"available":2400}'] };

Deno.test("amounts of money are read with their currency, ranges and thousands", () => {
  assertEquals(moneyAmounts(INVENTED), [50, 300, 3000, 10000]);
  assertEquals(moneyAmounts("من ٣ لـ ١٠ آلاف جنيه، أو EGP 3,800، أو $20"), [3800, 20, 3000, 10000]);
  assertEquals(moneyAmounts("الساعة ١٢ يوم ٢٨، بعد ٣ شهور، ١٠ جبنة"), []);
});

Deno.test("said amounts, sums, differences and monthly shares pass", async () => {
  const fine = "التصليح ٣٨٠٠ جنيه ومعاك ٢٤٠٠ جنيه، ناقصك ١٤٠٠ جنيه، يعني حوالي ٤٦٧ جنيه على ٣ شهور، والإجمالي ٦٢٠٠ جنيه.";
  const out = await guardMoney(fine, SOURCES, () => Promise.reject(new Error("no rewrite for a clean reply")));
  assertEquals(out, { reply: fine, unknown: [] });
});

Deno.test("invented amounts are rewritten once, and dropped if they stay", async () => {
  let asked = 0;
  const fixed = "التصليح ٣٨٠٠ جنيه، ومعنديش سعر موثوق للجديدة.";
  const rewritten = await guardMoney(INVENTED, SOURCES, (note) => {
    asked++;
    assertStringIncludes(note, "50، 300، 3000، 10000");
    return Promise.resolve(fixed);
  });
  assertEquals([rewritten.reply, asked], [fixed, 1]);
  const stubborn = await guardMoney(INVENTED, SOURCES, () => Promise.resolve(INVENTED));
  assertEquals(moneyAmounts(stubborn.reply), []);
  assertStringIncludes(stubborn.reply, "يوم ٢٨ ديسمبر");
  assertStringIncludes(stubborn.reply, "قولي إيه رأيك");
  const onlyInvented = await guardMoney("سعرها ٩٠٠٠ جنيه.", SOURCES, () => Promise.reject(new Error("down")));
  assertEquals(onlyInvented.reply, NO_PRICE_REPLY.ar);
  assert(!/مش|دلوقتي|حاجة|أدوّرلك/.test(inDialect(NO_PRICE_REPLY.ar, "SA")), inDialect(NO_PRICE_REPLY.ar, "SA"));
});

Deno.test("ids, dates and hours in the data excuse no price", async () => {
  const data = JSON.stringify({
    appointments: [{ id: "50aa1c3e-0300-4000-8000-000000000300", title: "الفني", at: "2026-12-28 12:00", updated_at: "2026-12-26T17:30:00+00:00" }],
    note: "ميعاد ٢٨ ديسمبر ٢٠٢٦ الساعة ١٢:٣٠",
    member_id: 3000,
    items: [{ name: "رز", quantity: 6, price: 60 }],
  });
  const sources = { own: ["معايا ٢٤٠٠ جنيه"], data: [data, JSON.stringify("٢٠٢٦-١٢-٢٨")] };
  const check = (reply: string) => guardMoney(reply, sources, () => Promise.reject(new Error("down")));
  for (const invented of ["٥٠ جنيه", "٣٠٠ جنيه", "٣٠٠٠ جنيه", "٢٠٢٦ جنيه"]) {
    assertEquals((await check(`سعرها ${invented}.`)).unknown.length, 1, invented);
  }
  assertEquals((await check("الرز بـ ٦٠ جنيه، ومعاك ٢٤٠٠ جنيه.")).unknown, []);
  const hours = { own: ["معايا ١٠٠ جنيه", "الفني الساعة ١٢ يوم ٢٨"], data: [] };
  for (const invented of [112, 128]) {
    assertEquals((await guardMoney(`سعرها ${invented} جنيه.`, hours, () => Promise.reject(new Error("down")))).unknown, [invented]);
  }
});

Deno.test("amounts with a currency, or 100 and more, still add up", async () => {
  const sources = { own: [JSON.stringify({ total: 500 }), "الزيت 60 جنيه والرز 40 جنيه"], data: [] };
  const out = await guardMoney("الاتنين 100 جنيه، والباقي 440 جنيه.", sources, () => Promise.reject(new Error("down")));
  assertEquals(out.unknown, []);
});

Deno.test("the price question reads what the customer said in the last day", () => {
  const now = Date.parse("2026-12-26T18:00:00Z");
  const turns = [
    { role: "user", text: "امبارح", at: "2026-12-25T10:00:00Z" },
    { role: "user", text: QUOTE, at: "2026-12-26T17:00:00Z" },
    { role: "assistant", text: "تمام", at: "2026-12-26T17:00:05Z" },
  ];
  assertEquals(saidLastDay(turns, ["x"], now), [QUOTE]);
  assertEquals(saidLastDay(null, ["x"], now), ["x"]);
});
