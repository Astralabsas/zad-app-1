import { assertEquals } from "jsr:@std/assert";
import { nameBook } from "./familyQuestion.ts";
import { readNews } from "./familyNews.ts";

const partner = (userId: string, alias: string) => ({ userId, memberId: userId, alias, label: alias, role: null, chatId: null });
const BOOK = nameBook([partner("um", "أم راشد"), partner("mira", "ميرة"), partner("hala", "هالة")], [{ name: "حمودي", relation: "son" }], null);

const FLIGHT = "خبر طارئ شركة الطيران قدمت رحلتي من ٩ المسا لين ٤ العصر … ما بروم اروح ويا ميرة ولا اجيب حمودي";

Deno.test("news that names somebody at home is read", () => {
  for (const said of [
    "مش هقدر أوصل ميرة", "مش هقدر أجيب حمودي من المدرسة النهارده", "أنا اللي هجيب حمودي النهارده",
    "ما اقدر اوصل ميرة المدرسة باجر", "ماني قادر أجيب حمودي", "ميرة تاخذ سيارتي وتمر على حمودي",
    "ما بروم اجيب حمودي", "ما اروم اودي ميرة المدرسة", "مب رايم اليوم.. ما يمديني امر على ميرة", FLIGHT,
  ]) assertEquals(!!readNews(said, BOOK), true, said);
});

Deno.test("everyday sentences are not news", () => {
  for (const said of [
    "مش هقدر أنام", "ما اروم اكل", "مش هقدر أدفع القسط", "ميرة حلوة", "حمودي جاب امتياز", "مين هيجيب حمودي؟",
    "مش هتقدر تجيب حمودي؟", "هههه مش هقدر أجيب حمودي", "لو مش هقدر أجيب حمودي هقولك", "مش هقدر أجيب العشا",
    "ما اروم اطلع من الدوام عندي تحقيق ويا المدير وما ابا حد يدري", "مش هقدر أجيب حمودي وما تقولش لحد", "مش قادر استحمل حمودي",
    "مش هقدر أنسى ميرة", "ميرة بتاخد حمودي من المدرسة كل يوم", "هجيب لميرة هدية", "مقدرتش أنام امبارح بسبب حمودي",
    "شركة الطيران قدمت رحلتي من ٩ لين ٤", "ما بروم اجيب الخبز", "حمودي مش هيقدر يروح التمرين", "اقدر أجيب حمودي",
    "قول لميرة تجيب الخبز",
  ]) assertEquals(readNews(said, BOOK), null, said);
});

Deno.test("what goes out is what changed, never why", () => {
  assertEquals(readNews(FLIGHT, BOOK)?.text, "قدمت رحلتي من ٩ المسا لين ٤ العصر، ما بروم اروح ويا ميرة ولا اجيب حمودي");
  for (const said of [
    "مش هقدر أجيب حمودي عشان عندي تحقيق مع المدير", "مش هقدر أجيب حمودي مديري وقفني", "عندي جلسة في المحكمة، مش هقدر أجيب حمودي",
  ]) assertEquals(readNews(said, BOOK)?.text, "مش هقدر أجيب حمودي", said);
});

Deno.test("a cut that would change the meaning, or a word that may be the reason or a surprise, is no offer", () => {
  for (const said of [
    "مش هقدر أجيب حمودي غير بعد ما اخلص الجلسة", "مش هقدر أجيب حمودي إلا لو هالة ساعدتني", "مش هقدر أروح تعبان نفسيا مع ميرة",
    "مش هقدر أجيب هدية حمودي", "مش هقدر آخد فلوس من هالة", "مش هقدر أوصل لحل مع هالة",
  ]) assertEquals(readNews(said, BOOK), null, said);
  for (const [said, text] of [
    ["مش هقدر أجيب حمودي غير بعد العصر", "مش هقدر أجيب حمودي غير بعد العصر"], ["مش هقدر أجيب حمودي قبل ٥", "مش هقدر أجيب حمودي قبل ٥"],
    ["مش هقدر أجيب دوا حمودي", "مش هقدر أجيب دوا حمودي"], ["غيرت ميعاد درس حمودي للساعة ٥", "غيرت ميعاد درس حمودي للساعة ٥"],
    ["خلاص دبرت نفسي ودفعت ١٣٠ درهم والحينه ميرة تروم تاخذ سيارتي وتمر على حمودي ١:٤٥", "ميرة تروم تاخذ سيارتي وتمر على حمودي ١:٤٥"],
  ]) assertEquals(readNews(said, BOOK)?.text, text, said);
});

Deno.test("news text never starts with a dangling و, while names starting with و keep it", () => {
  const fam = nameBook(
    [partner("karim", "كريم"), partner("sami", "سامي"), partner("wafaa", "وفاء")],
    [{ name: "ماما", relation: "mother" }, { name: "حمودي", relation: "son" }],
    null,
  );
  const res = readNews("أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور", fam);
  assertEquals(res?.text, "مش هقدر أودي ماما للدكتور");
  assertEquals(res?.ask, undefined);

  assertEquals(
    readNews("أنا تعبان وميرة تاخذ سيارتي وتمر على حمودي", BOOK)?.text,
    "ميرة تاخذ سيارتي وتمر على حمودي",
  );
  assertEquals(
    readNews("وفاء تاخذ سيارتي وتمر على حمودي", fam)?.text,
    "وفاء تاخذ سيارتي وتمر على حمودي",
  );
});

Deno.test("handover in the same message becomes an ask for that person with object and place", () => {
  const fam = nameBook(
    [
      partner("karim", "كريم"),
      partner("sami", "سامي"),
      partner("hala", "هالة"),
      partner("fahd", "فهد"),
      partner("noura", "نورة"),
    ],
    [{ name: "ماما", relation: "mother" }, { name: "أمي", relation: "mother" }, { name: "عم سيد", relation: "uncle" }],
    null,
  );

  // Exact exam message
  assertEquals(
    readNews("رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، كريم يوديها", fam)?.ask,
    { to: { id: "karim", name: "كريم" }, text: "تقدر تودي ماما للدكتور؟" },
  );

  // Variants
  for (const [said, to, text, gulf] of [
    ["مش هقدر أودي ماما للدكتور، كريم هيوديها", { id: "karim", name: "كريم" }, "تقدر تودي ماما للدكتور؟", false],
    ["مش هقدر أودي ماما للدكتور، وكريم ياخدها", { id: "karim", name: "كريم" }, "تقدر تاخد ماما للدكتور؟", false],
    ["مش هقدر أودي ماما للدكتور وكريم ياخدها", { id: "karim", name: "كريم" }, "تقدر تاخد ماما للدكتور؟", false],
    ["مش هقدر أودي ماما للدكتور، فهد يوصلها", { id: "fahd", name: "فهد" }, "تقدر توصل ماما للدكتور؟", false],
    ["مش هقدر أودي ماما للدكتور، خلي كريم يوديها", { id: "karim", name: "كريم" }, "تقدر تودي ماما للدكتور؟", false],
    ["مش هقدر أودي ماما للدكتور، هالة توديها", { id: "hala", name: "هالة" }, "تقدري تودي ماما للدكتور؟", false],
    ["ما اقدر اودي امي للدكتور، نورة توديها", { id: "noura", name: "نورة" }, "تقدرين تودين امي للدكتور؟", true],
    ["ما اقدر اودي امي للدكتور، فهد يوديها", { id: "fahd", name: "فهد" }, "تقدر تودي امي للدكتور؟", true],
  ] as const) {
    assertEquals(readNews(said, fam, gulf)?.ask, { to, text }, said);
  }
});

Deno.test("handover negatives produce no offer (or no ask for question/past stories)", () => {
  const fam = nameBook(
    [partner("karim", "كريم"), partner("sami", "سامي"), partner("hala", "هالة"), partner("fahd", "فهد")],
    [{ name: "ماما", relation: "mother" }, { name: "أمي", relation: "mother" }, { name: "عم سيد", relation: "uncle" }],
    null,
  );
  // Ambiguous object, no-account recipient, two possible recipients, private words, sensitive place, inline question
  for (const said of [
    "مش هقدر أودي ماما وهالة للدكتور، كريم يوديها",
    "مش هقدر أودي ماما للدكتور، عم سيد يوديها",
    "مش هقدر أودي ماما للدكتور، كريم أو سامي يوديها",
    "مش هقدر أودي ماما للدكتور، كريم وسامي يودوها",
    "مش هقدر أودي ماما للدكتور، كريم يوديها، أو سامي يوديها",
    "مش هقدر أودي ماما للدكتور، كريم يوديها؟",
    "مش هقدر أودي ماما للدكتور، كريم يوديها وماتقولش لحد",
    "ما اقدر اودي امي للدكتور، فهد يوديها وما ابا حد يدري",
    "مش هقدر أودي ماما للدكتور النفسي، كريم يوديها",
    "كريم كان بيوديها",
  ]) {
    assertEquals(readNews(said, fam), null, said);
  }
  // Separate question or past story must never become an ask
  for (const said of [
    "مش هقدر أودي ماما للدكتور. كريم يوديها؟",
    "مش هقدر أودي ماما للدكتور، كريم كان بيوديها",
  ]) {
    assertEquals(readNews(said, fam)?.ask, undefined, said);
  }
});
