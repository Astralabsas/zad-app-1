import { assertEquals } from "jsr:@std/assert@1";
import { asksWallet, guaranteedItem, guaranteeUntil, statedPayDay, walletNamed, withoutAskedWallet } from "./saidToKeep.ts";
import { forcedIntentTool } from "./forcedIntent.ts";
import { wantsForcedLog } from "./forcedLog.ts";

Deno.test("remember: every plain way of asking", () => {
  for (const m of [
    "افتكر إننا مابنشتريش حاجة مستعملة أبدا",
    "افتكر إنك بتكلمني بالعربي",
    "افتكر إنهم مابياكلوش سمك",
    "افتكر: إحنا مابنشتريش مستعمل",
    "افتكر كده: ابني عنده حساسية من الفول",
    "خد بالك إن أمي مابتاكلش ملح",
    "متنساش إن أبويا عنده سكر",
    "ماتنساش إننا بنصوم الاتنين والخميس كتير وأبويا كمان",
    "حط في بالك إننا ساكنين في الدور الرابع",
    "تذكر إننا ما نشتري مستعمل أبد",
  ]) {
    const got = forcedIntentTool(m, []);
    // يوم في الجملة = تذكير، مش حفظ.
    assertEquals(got, m.includes("الخميس") ? null : "remember", m);
  }
});

Deno.test("remember: a time keeps it a reminder, a question stays a question", () => {
  for (const m of ["متنساش تفكرني بكره", "متنساش إنك تفكرني بالدوا", "خد بالك إن الفني جاي بكره", "تذكر إن عندي موعد الساعة ٥", "افتكر: بكره الدكتور"]) {
    assertEquals(forcedIntentTool(m, []) === "remember", false, m);
  }
  assertEquals(forcedIntentTool("هو إنت فاكر إننا مابنشتريش مستعمل؟", []), null);
});

Deno.test("pay day: said with the money, in the middle of a longer message", () => {
  assertEquals(statedPayDay("التلاجة عطلت من ساعتين، والفني جاي يوم الاتنين. ومعايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١. نعمل إيه؟"), 1);
  assertEquals(statedPayDay("وأنا معايا ٢٤٠٠ بس لحد يوم ١. أعمل إيه؟"), null); // القبض ماتقالش
  assertEquals(statedPayDay("فاضلي 800 ريال لين الراتب يوم 27"), 27);
  assertEquals(statedPayDay("معايا ألفين لحد القبض يوم ٢٥"), 25);
});

Deno.test("pay day: not a condition, not somebody else, not a missing or wrong day", () => {
  for (const m of [
    "لو معايا ٢٤٠٠ لحد ما أقبض يوم ١ هيكفي",
    "أخويا معاه ٢٤٠٠ لحد ما يقبض يوم ١",
    "جوزي بيقول معايا ٥٠٠ لحد القبض يوم ١",
    "معايا ٢٤٠٠ جنيه لحد ما أقبض",
    "معايا ٢٤٠٠ لحد القبض يوم ٤٥",
    "معايا ٢٤٠٠ جنيه، أجيب إيه يوم ١؟",
  ]) assertEquals(statedPayDay(m), null, m);
});

Deno.test("wallet: named words are not asked about again", () => {
  assertEquals(walletNamed("دفعت ١٢٠٠ كاش"), "cash");
  assertEquals(walletNamed("دفعتها بالفيزا"), "other");
  assertEquals(walletNamed("اتخصم من الكرت"), "other");
  assertEquals(walletNamed("حولتها انستاباي"), "other");
  assertEquals(walletNamed("دفعت ١٢٠٠ مش كاش"), null);
  assertEquals(walletNamed("دفعت ١٢٠٠"), null);
  assertEquals(asksWallet("دفعتها كاش ولا كارت؟"), true);
  const said = "الفني صلحها ودفعت ١٢٠٠ كاش والضمان ٣ شهور";
  assertEquals(wantsForcedLog(said, "دفعتها كاش ولا كارت؟"), true);
  assertEquals(wantsForcedLog("١٢٠٠ كاش للفني اللي صلح التلاجة النهارده العصر", "دفعتها كاش ولا كارت؟"), true);
  assertEquals(wantsForcedLog("الفني عايز ١٢٠٠ للتصليح بتاع التلاجة اللي باظت", "دفعتها كاش ولا كارت؟"), false);
});

Deno.test("guarantee: months and years, from today", () => {
  assertEquals(guaranteeUntil("الفني صلحها ودفعت ١٢٠٠ كاش والضمان ٣ شهور", "2026-12-26"), "2027-03-26");
  assertEquals(guaranteeUntil("ضمانها سنة", "2026-12-26"), "2027-12-26");
  assertEquals(guaranteeUntil("الضمان سنتين", "2026-12-26"), "2028-12-26");
  assertEquals(guaranteeUntil("الضمان شهر", "2027-01-31"), "2027-02-28");
  for (const m of ["صرفت كام على التلاجة؟ والضمان لحد إمتى؟", "لو الضمان ٣ شهور هاخدها", "من غير ضمان", "دفعت ٢٠٠ للضمان الاجتماعي"]) {
    assertEquals(guaranteeUntil(m, "2026-12-26"), null, m);
  }
  assertEquals(guaranteedItem("صيانة تلاجة"), "تلاجة");
});

Deno.test("a wallet the customer named is not asked again", () => {
  const paid = "الفني صلحها ودفعت ١٢٠٠ كاش";
  assertEquals(withoutAskedWallet("دفعتها كاش ولا كارت؟", paid, true), "راجع الكارت وأكّده.");
  assertEquals(withoutAskedWallet("تمام، سجلتها.\nدفعتها كاش ولا كارت؟", paid, false), "تمام، سجلتها.");
  assertEquals(withoutAskedWallet("حمد لله إنها اتصلحت. دفعت بالكارت أو كاش؟", paid, true), "حمد لله إنها اتصلحت.");
});

Deno.test("the wallet question stays when the customer did not name one", () => {
  const q = "دفعتها كاش ولا كارت؟";
  for (const said of ["دفعت ١٢٠٠", "دفعت جزء كاش وجزء فيزا", "دفعت ١٢٠٠ مش كاش"]) assertEquals(withoutAskedWallet(q, said, true), q);
  assertEquals(withoutAskedWallet(q, "دفعت ١٢٠٠ كاش", false), q);
  assertEquals(withoutAskedWallet("الكاش اللي معاك ٥٠٠.", "دفعت ١٢٠٠ كاش", true), "الكاش اللي معاك ٥٠٠.");
});
