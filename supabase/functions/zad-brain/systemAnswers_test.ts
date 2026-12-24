import { assert, assertEquals, assertStringIncludes } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { EVAL_CASES } from "./evals/cases.ts";
import { type Ask, answerAsk, type AskFacts, parseAsk } from "./systemAnswers.ts";

const EXPECTED: Record<string, string> = {
  q_balance: "money_left", q_spent_food: "spent_category", q_gold: "gold", q_weather: "weather",
  q_reminders_list: "appointments", q_biggest_category: "top_category", q_daily_allowance: "daily",
  q_salary_day: "salary", q_subscriptions: "subscriptions", q_pantry_low: "low_stock",
  q_shopping_list: "shopping_list", q_medicines: "medicines", q_gold_24: "gold", q_weather_today: "weather",
  q_debts: "debts", dia_saudi_ask: "money_left", dia_saudi_question: "spent", dia_gulf_greeting: "howru",
  chat_hello: "greet_morning", chat_thanks: "thanks", chat_bye: "bye", chat_good_evening: "greet_evening",
  chat_how_are_you: "howru", chat_emoji_only: "ack", chat_ok: "ack",
};

Deno.test("of the eval set only the listed ids are answered by the system", () => {
  const got = Object.fromEntries(
    EVAL_CASES.flatMap((c) => {
      const a = parseAsk(c.message);
      return a ? [[c.id, a.kind]] : [];
    }),
  );
  assertEquals(got, EXPECTED);
  for (const c of EVAL_CASES) {
    if (["refusal", "child", "money_safety", "correction", "medicine"].includes(c.category)) assertEquals(parseAsk(c.message), null, c.id);
  }
});

const PHRASES: Record<Ask["kind"], string[]> = {
  money_left: ["فاضل كام", "باقي معايا كام الشهر ده؟", "كم باقي عندي؟", "معايا كام دلوقتي", "وش المتبقي من الراتب", "المتاح كام", "يا زاد فاضل كام في الميزانية"],
  spent: ["صرفت كام الشهر ده", "صرفنا قد ايه", "كم صرفت هالشهر", "وش صرفت", "مصروفي كام", "كام اللي صرفته"],
  spent_category: ["صرفت كام على الأكل", "كم صرفت على المطاعم هالشهر", "صرفت قد ايه في المواصلات", "وش صرفت على البنزين", "مصروف الفواتير كام", "صرفنا كام ع البقالة"],
  top_category: ["أكتر حاجة بصرف عليها ايه؟", "وش أكثر شي أصرف عليه", "فلوسي بتروح فين", "وين تروح فلوسي", "ايه أكبر بند الشهر ده", "أعلى مصروف عندي"],
  daily: ["أقدر أصرف كام في اليوم؟", "اصرف كام في اليوم", "كم أقدر أصرف باليوم", "يمديني أصرف كم باليوم", "مصروف النهارده كام", "كام في اليوم من غير ما اتزنق"],
  due: ["ايه اللي عليا ادفعه", "وش الفواتير الجاية", "ايه الالتزامات القادمة", "ايه القسط الجاي", "امتى الفاتورة الجاية", "ايش المستحق علي"],
  subscriptions: ["عندي اشتراكات ايه؟", "ايه اشتراكاتي", "وش اشتراكاتي", "ايه الاشتراكات اللي عندي", "اشتراكات ايه", "ايش الاشتراكات"],
  debts: ["عليا ديون قد ايه؟", "علي دين كم", "ديوني كام", "كم الديون اللي علي", "عليا كام دين", "الديون اللي عليا قد ايه"],
  salary: ["المرتب هينزل امتى؟", "متى ينزل الراتب", "امتى القبض", "هقبض امتى", "فاضل كام يوم على المرتب", "الراتب متى"],
  enough: ["هيكفي لآخر الشهر؟", "الفلوس هتكفي؟", "هل الراتب يكفي لين اخر الشهر", "الفلوس هتكفيني لحد المرتب", "تكفي الفلوس للراتب", "هتكفي لنهاية الشهر"],
  shopping_list: ["ايه اللي في قايمة الشرا؟", "قائمة التسوق", "وش في قائمة المشتريات", "وريني لستة المشتريات", "وش المقاضي", "ايه اللي محتاج اشتريه"],
  low_stock: ["ايه اللي قرب يخلص في البيت؟", "وش اللي بيخلص", "ايه ناقص في البيت", "ايه اللي هيخلص قريب", "وش ناقصنا", "ايه اللي خلص من المخزن"],
  have_item: ["عندنا لبن؟", "هل عندنا رز", "في عندنا زيت في البيت", "فيه بيض في التلاجة", "عندي سكر في البيت", "عندنا حليب"],
  appointments: ["عندي مواعيد ايه بكرة؟", "عندي ايه النهارده", "وش مواعيدي اليوم", "مواعيدي ايه", "امتى ميعادي الجاي", "علي وش باجر"],
  medicines: ["ادويتي ايه ومواعيدها امتى؟", "ادويتي ايه", "مواعيد ادويتي", "دوايا امتى", "وش ادويتي", "مواعيد دوايا متى"],
  gold: ["الدهب بكام؟", "جرام الدهب ٢٤ بكام؟", "كم سعر الذهب عيار 21", "سعر الذهب اليوم", "بكم جرام الذهب الحين", "الدهب عيار 18 بكام النهارده"],
  weather: ["الجو عامل ايه بكرة؟", "هتمطر النهارده؟", "كيف الجو اليوم", "وش الطقس باجر", "درجة الحرارة كام", "فيه مطر بكرة"],
  greet_morning: ["صباح الخير", "صباح الفل يا زاد", "صباح النور", "صَباحُ الخير!", "صباح الورد", "صباح الخيرات"],
  greet_evening: ["مساء الخير", "مساء الفل يا زاد", "مساء النور", "مساء الورد", "مسآء الخير", "مساء الخيرات."],
  thanks: ["شكرا", "متشكر جدا", "تسلم", "مشكور", "يعطيك العافية", "الف شكر"],
  bye: ["تصبح على خير", "تصبحي على خير", "مع السلامة", "باي", "سلام", "تصبحون على خير"],
  ack: ["تمام", "ماشي", "اوك", "ok", "👍", "زين"],
  howru: ["عامل ايه؟", "ازيك", "شلونك يا زاد", "كيف حالك", "كيفك", "وش أخبارك"],
  afford: ["أقدر أشتري غسالة ب 9000؟", "لو اشتريت موبايل بـ 12,000 جنيه", "ينفع اجيب جاكيت ب ٨٠٠", "يمديني أشتري جوال بـ 3000 ريال", "لو جبت تلاجة بسعر 15000", "هل اقدر اخد شنطة ب 500 دلوقتي"],
  restock: ["معايا 500 أجيب ايه للبيت؟", "معي ٢٠٠ ريال وش اشتري للبيت", "عندي 1000 جنيه اجيب ايه للبيت", "معايا 300 ايه اجيب للبيت", "اجيب ايه للبيت ب 400", "معي 150 ايش اشتري للبيت"],
};

Deno.test("Egyptian and Gulf phrasings of every kind", () => {
  for (const [kind, phrases] of Object.entries(PHRASES)) {
    for (const p of phrases) assertEquals(parseAsk(p)?.kind, kind, p);
  }
});

Deno.test("near misses stay with the model", () => {
  for (
    const p of [
      "صرفت كام الأسبوع اللي فات", "صرفت كام الشهر اللي فات", "مراتي صرفت كام", "ليه فاضل كام بس", "ازاي اوفر",
      "فاضل كام وصرفت كام", "فاضل كام؟ وصرفت كام؟", "مش عايز اعرف فاضل كام", "عندي مواعيد ايه الأسبوع الجاي",
      "ادوية ماما ايه", "الدولار بكام", "الجو في دبي ايه", "لو اشتريت عربية", "اقدر اشتري غسالة ب 9000 ولا استنى",
      "لو صرفت 150 كل يوم يبقى في الشهر كام", "معايا 500", "المرتب نزل", "تمام سجلها", "شكرا بس الرقم غلط",
      "عندنا ضيوف بكرة وعايزين نطبخ ايه", "الدهب هيغلى ولا يرخص",
    ]
  ) assertEquals(parseAsk(p), null, p);
});

const snap = (over: Record<string, unknown> = {}) => ({
  currency: "EGP", country: "EG", available: 3200, remaining: 4700, committed: 1500, spent: 5300, dailyAllowanceLeft: 320,
  byCategory: { "البقالة": 2100, "المطاعم": 900, "المواصلات": 400 },
  cycle: { start_day: 25, cycle_end: "2030-01-25", days_left: 10, timezone: "UTC" },
  now_local: { date: "2030-01-15", time_zone: "Africa/Cairo" },
  obligations: [{ title: "الإيجار", amount: 1500, next_due: "2030-01-20" }],
  upcoming: [], debts: [], shopping_list_pending: [], stock: [], appointments: [], medicines: [], weather: null,
  data_errors: [], ...over,
});
const ask = (message: string, facts: Partial<AskFacts> = {}) => answerAsk(parseAsk(message)!, { snap: snap(), ...facts });

Deno.test("replies say the numbers of the facts", () => {
  assertStringIncludes(ask("فاضل كام")!, "3,200 EGP");
  assertStringIncludes(ask("فاضل كام")!, "4,700 EGP");
  assertStringIncludes(ask("صرفت كام")!, "5,300 EGP");
  assertStringIncludes(ask("صرفت كام على الأكل")!, "3,000 EGP");
  assertStringIncludes(ask("أكتر حاجة بصرف عليها ايه")!, "البقالة بـ 2,100 EGP");
  assertStringIncludes(ask("أقدر أصرف كام في اليوم")!, "320 EGP");
  assertStringIncludes(ask("المرتب امتى")!, "25 يناير، يعني بعد 10 يوم");
  assertStringIncludes(ask("ايه اللي عليا ادفعه")!, "الإيجار: 1,500 EGP");
});

Deno.test("a missing fact is null, and zero is said only when the fact is zero", () => {
  const without = (over: Record<string, unknown>, message: string) => assertEquals(ask(message, { snap: snap(over) }), null, message);
  without({ available: null }, "فاضل كام");
  without({ spent: undefined }, "صرفت كام");
  without({ byCategory: {} }, "صرفت كام على الأكل");
  without({ byCategory: {} }, "أكتر حاجة بصرف عليها ايه");
  without({ dailyAllowanceLeft: null }, "أقدر أصرف كام في اليوم");
  without({ cycle: { start_day: null, cycle_end: "2030-02-01", days_left: 17 } }, "المرتب امتى");
  without({ obligations: [] }, "ايه اللي عليا ادفعه");
  without({ debts: undefined }, "عليا ديون قد ايه");
  without({}, "عندي اشتراكات ايه");
  without({}, "عندنا لبن");
  without({}, "ايه اللي قرب يخلص");
  without({}, "ادويتي ايه");
  without({}, "الجو عامل ايه بكرة");
  without({ data_errors: [{ source: "x" }] }, "فاضل كام");
  assertEquals(ask("فاضل كام", { minor: true }), null);
  assertStringIncludes(ask("صرفت كام", { snap: snap({ spent: 0 }) })!, "0 EGP");
  assertStringIncludes(ask("عليا ديون قد ايه")!, "مفيش ديون");
  assertStringIncludes(ask("قايمة التسوق")!, "فاضية");
});

Deno.test("home, day, gold and weather answers", () => {
  const s = snap({
    stock: [{ name: "لبن جهينة", qty: 2, unit: "علبة", daysLeft: 6 }, { name: "الزيت", qty: 0, daysLeft: 0 }],
    medicines: [{ name: "دوا الضغط", for: null, times: "09:00" }, { name: "دوا ماما", for: "ماما", times: "10:00" }],
    appointments: [{ title: "دكتور", starts_at: "2030-01-16T10:00:00Z" }],
    weather: { place: "القاهرة", days: [{ date: "2030-01-16", sky: "غيوم", max: 20, min: 11, rain_mm: 0 }] },
  });
  assertStringIncludes(ask("عندنا لبن", { snap: s })!, "2 علبة");
  assertStringIncludes(ask("عندنا زيت", { snap: s })!, "خلص");
  assertStringIncludes(ask("ايه اللي قرب يخلص", { snap: s })!, "الزيت");
  const meds = ask("ادويتي ايه", { snap: s })!;
  assertStringIncludes(meds, "دوا الضغط: 09:00");
  assert(!meds.includes("ماما"));
  assertStringIncludes(ask("عندي مواعيد ايه بكرة", { snap: s })!, "دكتور");
  assertStringIncludes(ask("عندي مواعيد ايه النهارده", { snap: s })!, "مفيش");
  assertStringIncludes(ask("هتمطر بكرة", { snap: s })!, "مفيش مطر متوقع");
  const gold = ask("الدهب عيار 21 بكام", { quotes: [{ karat: "21", price: 6120, currency: "EGP", source: "العين", samples: 3 }] })!;
  assertStringIncludes(gold.split(".")[0], "6,120 EGP حسب العين");
  assertEquals(ask("الدهب عيار 24 بكام", { quotes: [] }), null);
  assertEquals(ask("تمام", { openQuestion: true }), null);
  assertEquals(ask("تمام", { openQuestion: null }), null);
  assert(ask("تمام", { openQuestion: false }));
  assertStringIncludes(ask("صباح الخير", { snap: snap({ obligations: [{ title: "النت", amount: 450, next_due: "2030-01-17" }] }) })!, "النت");
});

const ledger = (opening: number) => ({
  as_of: "2030-01-15", horizon_days: 11, opening_balance: opening, daily_burn: 100, cycle_end: "2030-01-25",
  event_days: [{ date: "2030-01-20", events: [{ kind: "obligation", title: "الإيجار", amount: -1500 }] }],
});

Deno.test("enough until payday: yes, short before a bill, salary day unknown", () => {
  const yes = ask("الفلوس هتكفي", { ledger: ledger(4000) })!;
  assertStringIncludes(yes, "أيوه");
  assertStringIncludes(yes, "الإيجار");
  // 9 days before payday: 2000 - 900 - 1500 = -400, and (2000 - 1500) / 9 = 55 a day.
  const no = ask("الفلوس هتكفي", { ledger: ledger(2000) })!;
  assertStringIncludes(no, "هتقصر 400 EGP");
  assertStringIncludes(no, "55 EGP في اليوم");
  const month = ask("الفلوس هتكفي", { ledger: ledger(4000), snap: snap({ cycle: { start_day: null, cycle_end: "2030-01-25" } }) })!;
  assertStringIncludes(month, "لآخر الشهر");
  assertEquals(ask("الفلوس هتكفي", { ledger: null }), null);
  assertEquals(ask("الفلوس هتكفي", { ledger: { ...ledger(4000), daily_burn: 0 } }), null);
});

Deno.test("can I buy it", () => {
  assertStringIncludes(ask("اقدر اشتري غسالة ب 1000", { ledger: ledger(4000) })!, "أيوه تقدر");
  const tight = ask("اقدر اشتري غسالة ب 2600", { ledger: ledger(4000) })!;
  assertStringIncludes(tight, "غسالة");
  assertStringIncludes(tight, "الإيجار (1,500 EGP)");
  assertStringIncludes(tight, "بعد القبض يوم 25 يناير");
  assertStringIncludes(ask("اقدر اشتري غسالة ب 100", { ledger: ledger(2000) })!, "من غير الشرا");
});

Deno.test("restock text loses the model's asides, and an error is null", () => {
  const text = "الميزانية: 500 EGP.\nضروري مادخلش في الفلوس (قوله بوضوح):\n- رز — 80 EGP";
  assertEquals(ask("معايا 500 اجيب ايه للبيت", { restock: text }), "الميزانية: 500 EGP.\nضروري مادخلش في الفلوس:\n- رز — 80 EGP");
  assertEquals(ask("معايا 500 اجيب ايه للبيت", { restock: "مفيش حاجة مستحقة — قول للعميل كده." }), null);
});
