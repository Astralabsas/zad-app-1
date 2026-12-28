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
