import { assert, assertEquals } from "jsr:@std/assert@1";
import { PROACTIVE_MARK } from "../_shared/conversationLog.ts";
import { asksShopPlan, mayBeShopAsk, parseShopDays, readShopAsk, type RecentTurn } from "./shopAsk.ts";

const NOW = Date.parse("2026-12-29T12:00:00Z");
const minsAgo = (m: number) => new Date(NOW - m * 60_000).toISOString();

Deno.test("asksShopPlan preserves all original positive and negative cases", () => {
  for (const q of [
    "اعملي خطة شراء للبيت",
    "أشتري إيه ومنين؟",
    "اشتري ايه النهارده ومنين من المحلات اللي جنبي وايه الارخص",
    "إيه الناقص الضروري وأجيبه منين؟",
    "قولي ايه اللي ناقص ومن أرخص محل",
    "عايز قايمة مشتريات بالأرخص",
    "وش أشتري ومن وين؟",
    "وش ناقصنا ومن أي محل أرخص",
    "نجيب إيه من السوبر ماركت؟",
    "ناقصني إيه وأقرب محل فين",
  ]) assert(asksShopPlan(q), `expected true: ${q}`);

  for (const q of [
    "ألاقي الزيت فين؟",
    "أرخص مكان للبن فين",
    "اشتريت عيش من المحل",
    "أشتري إيه هدية لماما ومنين؟",
    "ناقصني فلوس أجيبها منين",
    "الدوا الناقص أجيبه منين؟",
    "فين المحل اللي روحناه امبارح",
    "إيه الخطة لبكرة؟",
    "عايز أشتري موبايل منين؟",
    "أشتري إيه ألبسه في الفرح ومنين هدوم",
    "الورق ناقص توقيع",
    "ضيف لبن على القايمة",
    "مين هيروح السوبر ماركت؟",
    "إيه أرخص تلاجة",
    "قايمة المشتريات اتمسحت",
  ]) assert(!asksShopPlan(q), `expected false: ${q}`);
});

Deno.test("Egyptian wordings (15+) match readShopAsk with expected days and bare flag", () => {
  const recentShop: RecentTurn[] = [
    { role: "user", text: "أشتري إيه ومنين؟", at: minsAgo(6) },
    { role: "assistant", text: "ناقص فعلاً في البيت:\n• رز: أرخص سعر أعرفه 32 جنيه في ماركت النور", at: minsAgo(5) },
  ];

  const cases: Array<{ q: string; recent?: RecentTurn[]; days: number | null; bare?: boolean }> = [
    { q: "أشتري إيه يكفي أسبوع؟", days: 7 },
    { q: "أشتري إيه يكفينا أسبوعين؟", days: 14 },
    { q: "حاجات البيت تكفي 5 أيام", days: 5 },
    { q: "عايز خطة شراء بالكميات والأماكن", days: null },
    { q: "خطة مشتريات بالكميات والأسعار", days: null },
    { q: "خطة مشتريات لمدة شهر", days: 30 },
    { q: "قايمة الشراء للأسبوع", days: 7 },
    { q: "قولي الكميات والمحلات", days: null },
    { q: "خطة بالكميات والأماكن", days: null },
    { q: "طلبات البيت لمدة تلات أيام", days: 3 },
    { q: "خزين البيت يكفي نص شهر", days: 15 },
    { q: "اعملي خطة", days: null, bare: true },
    { q: "عايز خطة لأسبوع", days: 7, bare: true },
    { q: "منين؟", recent: recentShop, days: null },
    { q: "أجيب كام؟", recent: recentShop, days: null },
    { q: "هيكلف كام؟", recent: recentShop, days: null },
    { q: "يكفي قد إيه؟", recent: recentShop, days: null },
    { q: "أشتري امتى؟", recent: recentShop, days: null },
    { q: "فين الخطة؟", recent: recentShop, days: null },
  ];

  assert(cases.length >= 15);
  for (const c of cases) {
    const r = readShopAsk(c.q, c.recent, NOW);
    assert(r !== null, `expected match for Egyptian: ${c.q}`);
    assertEquals(r.days, c.days, `days mismatch for: ${c.q}`);
    assertEquals(Boolean(r.bare), Boolean(c.bare), `bare mismatch for: ${c.q}`);
    assert(mayBeShopAsk(c.q), `mayBeShopAsk should be true for: ${c.q}`);
  }
});

Deno.test("Gulf wordings (10+) match readShopAsk with expected days and bare flag", () => {
  const recentShop: RecentTurn[] = [
    { role: "user", text: "وش أشتري ومن وين؟", created_at: minsAgo(10) },
    { role: "assistant", text: "قايمة الشراء: رز وسكر من سوق النخيل", created_at: minsAgo(9) },
  ];

  const cases: Array<{ q: string; recent?: RecentTurn[]; days: number | null; bare?: boolean }> = [
    { q: "وش أشتري يكفينا أسبوعين؟", days: 14 },
    { q: "مقاضي أسبوع", days: 7 },
    { q: "أغراض البيت لمدة 10 أيام", days: 10 },
    { q: "رتبلنا مقاضي أسبوعين بالأسعار والمحلات", days: 14 },
    { q: "أغراض البيت تكفي ثلاث أسابيع", days: 21 },
    { q: "أبي خطة مشتريات لمدة عشرة أيام", days: 10 },
    { q: "سويلي خطة", days: null, bare: true },
    { q: "أبغى خطة لأسبوعين", days: 14, bare: true },
    { q: "من وين؟", recent: recentShop, days: null },
    { q: "قد إيش أجيب؟", recent: recentShop, days: null },
    { q: "بكم يطلع؟", recent: recentShop, days: null },
    { q: "وين الخطة؟", recent: recentShop, days: null },
  ];

  assert(cases.length >= 10);
  for (const c of cases) {
    const r = readShopAsk(c.q, c.recent, NOW);
    assert(r !== null, `expected match for Gulf: ${c.q}`);
    assertEquals(r.days, c.days, `days mismatch for: ${c.q}`);
    assertEquals(Boolean(r.bare), Boolean(c.bare), `bare mismatch for: ${c.q}`);
    assert(mayBeShopAsk(c.q), `mayBeShopAsk should be true for: ${c.q}`);
  }
});

Deno.test("parseShopDays handles digits, Arabic words, and bounds 1..60", () => {
  assertEquals(parseShopDays("لأسبوع"), 7);
  assertEquals(parseShopDays("لأسبوعين"), 14);
  assertEquals(parseShopDays("3 أسابيع"), 21);
  assertEquals(parseShopDays("تلات أسابيع"), 21);
  assertEquals(parseShopDays("ثلاث أسابيع"), 21);
  assertEquals(parseShopDays("لمدة شهر"), 30);
  assertEquals(parseShopDays("نص شهر"), 15);
  assertEquals(parseShopDays("نصف شهر"), 15);
  assertEquals(parseShopDays("ليوم"), 1);
  assertEquals(parseShopDays("يومين"), 2);
  assertEquals(parseShopDays("3 أيام"), 3);
  assertEquals(parseShopDays("تلات أيام"), 3);
  assertEquals(parseShopDays("ثلاثة أيام"), 3);
  assertEquals(parseShopDays("أربع أيام"), 4);
  assertEquals(parseShopDays("خمس أيام"), 5);
  assertEquals(parseShopDays("ست أيام"), 6);
  assertEquals(parseShopDays("سبع أيام"), 7);
  assertEquals(parseShopDays("عشر أيام"), 10);
  assertEquals(parseShopDays("عشرة أيام"), 10);
  assertEquals(parseShopDays("لـ10 أيام"), 10);
  assertEquals(parseShopDays("لمدة ١٤ يوم"), 14);
  assertEquals(parseShopDays("0 يوم"), null);
  assertEquals(parseShopDays("90 يوم"), null);
  assertEquals(parseShopDays("اليوم"), null);
  assertEquals(parseShopDays("أشتري إيه ومنين"), null);
});

Deno.test("follow-up window (30 min) and topic interruption boundaries", () => {
  const shopAt30: RecentTurn[] = [{ role: "user", text: "أشتري إيه ومنين؟", at: minsAgo(30) }];
  const shopAt31: RecentTurn[] = [{ role: "user", text: "أشتري إيه ومنين؟", at: minsAgo(31) }];
  const shopFuture: RecentTurn[] = [{ role: "user", text: "أشتري إيه ومنين؟", at: new Date(NOW + 60_000).toISOString() }];

  assertEquals(readShopAsk("منين؟", shopAt30, NOW), { days: null });
  assertEquals(readShopAsk("لـ10 أيام", shopAt30, NOW), { days: 10 });
  assertEquals(readShopAsk("منين؟", shopAt31, NOW), null);
  assertEquals(readShopAsk("منين؟", shopFuture, NOW), null);

  // Newer non-shopping topic after shopping turn blocks follow-ups
  const interrupted: RecentTurn[] = [
    { role: "user", text: "أشتري إيه ومنين؟", at: minsAgo(15) },
    { role: "assistant", text: "ناقص فعلاً في البيت: رز وسكر", at: minsAgo(14) },
    { role: "user", text: "عندي موعد دكتور بكرة الساعة 5", at: minsAgo(4) },
    { role: "assistant", text: "سجلت موعد الدكتور بكرة الساعة 5", at: minsAgo(3) },
  ];
  assertEquals(readShopAsk("فين؟", interrupted, NOW), null);
  assertEquals(readShopAsk("امتى؟", interrupted, NOW), null);
  assertEquals(readShopAsk("اعملي خطة", interrupted, NOW), null);

  // Greeting only still allows bare plan, not a bare follow-up like "منين؟"
  const greetingOnly: RecentTurn[] = [{ role: "user", text: "السلام عليكم", at: minsAgo(2) }];
  assertEquals(readShopAsk("اعملي خطة", greetingOnly, NOW), { days: null, bare: true });
  assertEquals(readShopAsk("منين؟", greetingOnly, NOW), null);
});

Deno.test("everyday sentences (20+) that MUST NOT match readShopAsk", () => {
  const recentTrip: RecentTurn[] = [{ role: "user", text: "عايزين نطلع رحلة إسكندرية الويكند", at: minsAgo(5) }];
  const recentStudy: RecentTurn[] = [{ role: "user", text: "عندي امتحان رياضيات الأسبوع الجاي", at: minsAgo(8) }];
  const recentBudget: RecentTurn[] = [{ role: "user", text: "عايز أظبط ميزانية المرتب الشهر ده", at: minsAgo(10) }];
  const staleShop: RecentTurn[] = [{ role: "user", text: "أشتري إيه ومنين؟", at: minsAgo(31) }];

  const negatives: Array<{ q: string; recent?: RecentTurn[]; why: string }> = [
    { q: "اعملي خطة لرحلة إسكندرية", why: "trip plan" },
    { q: "عايز خطة سفر لمدة أسبوع", why: "travel plan" },
    { q: "سويلي خطة مذاكرة للامتحان", why: "study plan" },
    { q: "اعملي خطة ميزانية للشهر", why: "budget plan" },
    { q: "عايز خطة توفير من المرتب", why: "saving plan" },
    { q: "أشتري إيه هدية لماما ومنين؟", why: "gift" },
    { q: "أشتري إيه ألبسه في الفرح ومنين هدوم", why: "clothes" },
    { q: "ألاقي بنادول فين؟", why: "medicine by name" },
    { q: "الدوا الناقص أجيبه منين؟", why: "medicine" },
    { q: "فينك؟", why: "where are you (EG)" },
    { q: "وينك؟", why: "where are you (Gulf)" },
    { q: "أنت فين دلوقتي؟", why: "where are you" },
    { q: "فاضل كام يوم على المرتب؟", why: "days left to payday (EG)" },
    { q: "باقي كم يوم على الراتب؟", why: "days left to payday (Gulf)" },
    { q: "امتى الميعاد؟", why: "when is the appointment (EG)" },
    { q: "متى موعد الدكتور؟", why: "when is the appointment (Gulf)" },
    { q: "بكام؟", recent: recentTrip, why: "follow-up after another subject (trip)" },
    { q: "منين؟", recent: staleShop, why: "follow-up after 31 minutes" },
    { q: "اعملي خطة", recent: recentTrip, why: "bare plan after recent trip" },
    { q: "اعملي خطة", recent: recentStudy, why: "bare plan after recent study" },
    { q: "سويلي خطة", recent: recentBudget, why: "bare plan after recent budget" },
    { q: "الساعة كام دلوقتي؟", why: "clock time" },
    { q: "عايز أشتري موبايل منين؟", why: "electronics" },
    { q: "قايمة المشتريات اتمسحت", why: "statement about deleted list" },
  ];

  assert(negatives.length >= 20);
  for (const n of negatives) {
    assertEquals(readShopAsk(n.q, n.recent, NOW), null, `should NOT match (${n.why}): ${n.q}`);
  }
});

Deno.test("right after the plan, a sentence that saves, sends or asks about something else is not a follow-up", () => {
  const now = Date.parse("2027-01-10T10:00:00Z");
  const recent: RecentTurn[] = [{ role: "user", text: "أشتري إيه ومنين؟", at: new Date(now - 60_000).toISOString() }];
  for (const said of [
    "ضيف كيلو جزر للأسبوع", "اشتريت جبنة بكام وعشرين", "بابا راجع امتى", "سجل مشتريات الأسبوع 300", "فكرني أشتري عيش بكرة",
    "ضيف بصل على قايمة المشتريات لمدة أسبوع", "ابعت لسعاد القايمة", "الجزر فين", "المدرسة فاتحة امتى", "عندي كام طلب",
  ]) assertEquals(readShopAsk(said, recent, now), null, said);
  for (const said of ["طب أجيبهم منين وكام واحدة", "فين الخطة ومنين", "وقد إيه ولمدة قد إيه", "مين متوفر عنده المنتج ومنين", "أرخص هنا ولا هنا"]) {
    assert(readShopAsk(said, recent, now) !== null, said);
  }
});

Deno.test("shortage lists and the places to buy from are asks of their own", () => {
  for (const q of [
    "خطة للنواقص", "لستة النواقص", "ليستة النواقص", "اعملي ليستة الشرا", "اعملي لستة ال نواقص", "قايمة الطلبات",
    "حدد النواقص", "جهز السلة", "قولي النواقص", "هات النواقص", "الأماكن اللي أشتري منها", "حدد المحلات اللي هنجيب منها",
    "عاوز تقرير بالحاجات اللي محتاج أشتريها ومنين", "اعملي تقرير بالاحتياجات والأسعار", "ممكن تقولي احتياجات البيت كلها بالأماكن",
    "جهزلي طلبات السوبر ماركت", "رتبلي مشوار السوق", "إيه اللي قرب يخلص عندنا وأجيبه منين",
  ]) assert(readShopAsk(q, [], NOW) !== null, q);
});

Deno.test("a reminder Zad sent by itself is not the subject of the talk", () => {
  const rent: RecentTurn = { role: "assistant", text: `${PROACTIVE_MARK}فكرة: إيجار الشقة بعد يومين`, at: minsAgo(1) };
  assertEquals(readShopAsk("إعملي خطة", [rent], NOW), { days: null, bare: true });
  assertEquals(readShopAsk("إعملي خطة", [{ ...rent, text: "إيجار الشقة بعد يومين" }], NOW), null);
});

Deno.test("item 2: new Gulf/Levantine askings match readShopAsk", () => {
  for (const q of [
    "بدي قائمة المشتريات",
    "أعطيني النواقص",
    "شو بدي أشتري للبيت؟",
    "وش أشتري للبيت؟",
  ]) {
    assert(readShopAsk(q, [], NOW) !== null, `expected match: ${q}`);
    assert(mayBeShopAsk(q), `expected mayBeShopAsk: ${q}`);
  }
});


Deno.test("the owner on his way to the shops asks for a plan and is heard (2026-12-31)", () => {
  for (const q of [
    "أنا نازل اشتري طلبات في خطة تتعمل",
    "عاوز خطة اشتري ايه",
    "خطة أشتري إيه",
    "رايح أتسوق اعملي خطة",
    "نازل السوق أجيب ايه",
    "رايح البقالة وش أجيب",
    "نازلة أشتري طلبات البيت",
    "إيه اللي ناقصني أشتريه؟",
    "ما الذي ينقصني للتسوق؟",
  ]) assert(readShopAsk(q, [], NOW) !== null, `expected match: ${q}`);

  for (const q of [
    "أنا نازل أشتري عيش",
    "نازل السوق",
    "نازل أشتري هدية اعملي خطة",
    "رايح الشغل اعملي خطة لليوم",
    "عايز خطة أشتري شقة",
    "نازل أجيب الولاد من المدرسة",
    "بابا رايح السوبر ماركت يجيب إيه لماما هدية",
    "ضيف لبن على القايمة وأنا نازل أشتري",
    "كريم نازل يجيب طلبات البيت",
    "إيه خطة بكرة",
  ]) assertEquals(readShopAsk(q, [], NOW), null, `should not match: ${q}`);
});

Deno.test("readShopAsk: a plan that also asks to move named items to the list goes to the model, not the shop report", () => {
  for (const s of [
    "اعملي خطة شرا للأسبوع: لبن ورز وزيت، وانقلهم لقائمة التسوق",
    "ضيفهم للستة",
    "حط اللبن والعيش في القايمة",
  ]) assertEquals(readShopAsk(s), null, s);
  assertEquals(readShopAsk("اعملي خطة شرا للأسبوع")?.days, 7);
});
