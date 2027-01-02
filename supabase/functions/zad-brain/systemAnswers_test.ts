import { assert, assertEquals, assertStringIncludes } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { EVAL_CASES } from "./evals/cases.ts";
import {
  type Ask, answerAsk, type AskFacts, type AskSpendRow, cycleWindow, foldSpend, leftAfter, moneySnap, parseAsk, periodRange, sameDaysBefore,
} from "./systemAnswers.ts";

const EXPECTED: Record<string, string> = {
  q_balance: "money_left", q_spent_food: "spent_category", q_gold: "gold", q_dollar: "fx", q_weather: "weather",
  q_reminders_list: "appointments", q_biggest_category: "top_category", q_last_week: "spent_period", q_daily_allowance: "daily",
  q_salary_day: "salary", q_subscriptions: "subscriptions", q_pantry_low: "low_stock",
  q_shopping_list: "shopping_list", q_medicines: "medicines", q_euro: "fx", q_gold_24: "gold", q_riyal: "fx", q_weather_today: "weather",
  q_debts: "debts", q_recipe: "recipes", q_forecast: "forecast", q_compare_month: "compare",
  dia_saudi_ask: "money_left", dia_saudi_question: "spent", dia_gulf_greeting: "howru",
  chat_hello: "greet_morning", chat_thanks: "thanks", chat_bye: "good_night", chat_good_evening: "greet_evening",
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

const PHRASES: Record<Exclude<Ask["kind"], "home_matter">, string[]> = {
  money_left: ["فاضل كام", "كام فاضل", "باقي معايا كام الشهر ده؟", "كم باقي عندي؟", "معايا كام دلوقتي", "كام معايا", "وش المتبقي من الراتب", "المتاح", "رصيدي", "رصيدي كام", "يا زاد فاضل كام في الميزانية", "فاضل كام من المرتب", "الميزانية فاضل فيها كام"],
  spent: ["صرفت كام الشهر ده", "صرفنا قد ايه", "كم صرفت هالشهر", "وش صرفت", "مصروفي كام", "كام اللي صرفته", "مصاريفي كام"],
  spent_category: ["صرفت كام على الأكل", "كم صرفت على المطاعم هالشهر", "صرفت قد ايه في المواصلات", "وش صرفت على البنزين", "مصروف الفواتير كام", "صرفنا كام ع البقالة"],
  spent_period: ["صرفت كام النهارده", "صرفت كام امبارح", "كم صرفت هالأسبوع", "صرفت كام الأسبوع اللي فات", "صرفت كام الشهر اللي فات", "وش صرفت الأسبوع الماضي"],
  analyze: ["حلّل مصاريفي الشهر ده", "حلل مصاريفي", "حلل لي صرفي", "ملخص مصاريفي", "تحليل المصاريف الشهر ده", "وضحلي ميزانيتي"],
  compare: ["الشهر ده صرفت أكتر من اللي فات؟", "صرفت اكتر من الشهر الماضي", "قارن بالشهر اللي فات", "قارن لي مصاريفي بالشهر اللي فات", "هل صرفنا اقل من الشهر اللي فات", "هالشهر صرفت أكثر من الشهر الماضي"],
  forecast: ["توقّع مصاريف الشهر الجاي", "متوقع اصرف كام الشهر ده؟", "هصرف كام لآخر الشهر", "توقع مصروفي الشهر القادم", "المتوقع اصرف كام الشهر الجاي", "توقع لي مصاريفي الشهر الجاي"],
  save_more: ["أوفّر أكتر إزاي الشهر ده؟", "ازاي اوفر", "كيف أوفر فلوس", "اوفر منين", "ازاي نوفر اكتر", "أوفر ازاي الشهر ده"],
  recipes: ["اقترح وصفة من الثلاجة", "أطبخ إيه من اللي عندي؟", "اقترح وجبة للغداء", "وش اطبخ اليوم", "اقترح عليا أكلة", "هناكل ايه النهارده", "اطبخ ايه على الغدا", "اقترح لي وصفة سريعة تستخدم هذه المكونات التي تنتهي قريباً: لبن، جبنة، طماطم"],
  fx: ["الدولار بكام", "سعر اليورو", "الريال السعودي بكام جنيه؟", "100 دولار بكام", "كم سعر الدرهم اليوم", "بكام الدولار النهارده", "الدولار بكام النهارده", "الدولار عامل كام دلوقتي"],
  salam: ["السلام عليكم", "سلام عليكم", "السلام عليكم ورحمة الله", "السلام عليكم ورحمة الله وبركاته", "السلام عليكم يا زاد", "سلام عليكم!"],
  hello: ["مرحبا", "أهلاً", "هلا والله", "هاي", "اهلا وسهلا", "هلا هلا"],
  good_night: ["تصبح على خير", "تصبحي على خير", "تصبحون على خير", "تصبح على خير يا زاد", "تصبحوا على خير", "تصبح علي خير"],
  top_category: ["أكتر حاجة بصرف عليها ايه؟", "وش أكثر شي أصرف عليه", "فلوسي بتروح فين", "وين تروح فلوسي", "ايه أكبر بند الشهر ده", "أعلى مصروف عندي"],
  daily: ["أقدر أصرف كام في اليوم؟", "اصرف كام في اليوم", "كم أقدر أصرف باليوم", "يمديني أصرف كم باليوم", "مصروف النهارده كام", "كام في اليوم من غير ما اتزنق"],
  due: ["ايه اللي عليا ادفعه", "وش الفواتير الجاية", "ايه الالتزامات القادمة", "ايه القسط الجاي", "امتى الفاتورة الجاية", "ايش المستحق علي"],
  subscriptions: ["عندي اشتراكات ايه؟", "ايه اشتراكاتي", "وش اشتراكاتي", "ايه الاشتراكات اللي عندي", "اشتراكات ايه", "ايش الاشتراكات", "اشتراكاتي كام"],
  debts: ["عليا ديون قد ايه؟", "علي دين كم", "ديوني كام", "كم الديون اللي علي", "عليا كام دين", "الديون اللي عليا قد ايه"],
  salary: ["المرتب هينزل امتى؟", "متى ينزل الراتب", "امتى القبض", "هقبض امتى", "فاضل كام يوم على المرتب", "الراتب متى"],
  enough: ["هيكفي لآخر الشهر؟", "الفلوس هتكفي؟", "هل الراتب يكفي لين اخر الشهر", "الفلوس هتكفيني لحد المرتب", "تكفي الفلوس للراتب", "هتكفي لنهاية الشهر", "الفلوس هتكفي ولا لأ", "هتكفي الفلوس"],
  shopping_list: ["ايه اللي في قايمة الشرا؟", "قائمة التسوق", "وش في قائمة المشتريات", "وريني لستة المشتريات", "وش المقاضي", "ايه اللي محتاج اشتريه", "القايمة فيها ايه", "محتاج اشتري ايه للبيت", "اجيب ايه من السوق"],
  low_stock: ["ايه اللي قرب يخلص في البيت؟", "وش اللي بيخلص", "ايه ناقص في البيت", "ايه اللي هيخلص قريب", "وش ناقصنا", "ايه اللي خلص من المخزن", "ناقصنا ايه في البيت", "البيت ناقصه ايه"],
  have_item: ["عندنا لبن؟", "هل عندنا رز", "في عندنا زيت في البيت", "فيه بيض في التلاجة", "عندي سكر في البيت", "عندنا حليب", "عندي مية قد إيه؟", "فاضل رز كام", "كام فاضل من اللبن"],
  appointments: ["عندي مواعيد ايه بكرة؟", "عندي ايه النهارده", "وش مواعيدي اليوم", "مواعيدي ايه", "امتى ميعادي الجاي", "علي وش باجر", "ورايا ايه النهارده", "بكرة عندي ايه"],
  medicines: ["ادويتي ايه ومواعيدها امتى؟", "ادويتي ايه", "مواعيد ادويتي", "دوايا امتى", "وش ادويتي", "مواعيد دوايا متى", "الدوا بتاعي امتى", "ميعاد الدوا الساعة كام", "امتى الدوا الجاي"],
  gold: ["الدهب بكام؟", "جرام الدهب ٢٤ بكام؟", "كم سعر الذهب عيار 21", "سعر الذهب اليوم", "بكم جرام الذهب الحين", "الدهب عيار 18 بكام النهارده", "عيار 21 بكام", "الدهب عامل كام"],
  weather: ["الجو عامل ايه بكرة؟", "هتمطر النهارده؟", "كيف الجو اليوم", "وش الطقس باجر", "درجة الحرارة كام", "فيه مطر بكرة"],
  greet_morning: ["صباح الخير", "صباح الفل يا زاد", "صباح النور", "صَباحُ الخير!", "صباح الورد", "صباح الخيرات"],
  greet_evening: ["مساء الخير", "مساء الفل يا زاد", "مساء النور", "مساء الورد", "مسآء الخير", "مساء الخيرات."],
  thanks: ["شكرا", "متشكر جدا", "تسلم", "مشكور", "يعطيك العافية", "الف شكر"],
  bye: ["مع السلامة", "باي", "باي باي", "مع السلامه", "مع السلامة يا زاد", "باي!"],
  ack: ["تمام", "ماشي", "اوك", "ok", "👍", "زين"],
  howru: ["عامل ايه؟", "ازيك", "شلونك يا زاد", "كيف حالك", "كيفك", "وش أخبارك", "عاملة ايه"],
  afford: ["أقدر أشتري غسالة ب 9000؟", "لو اشتريت موبايل بـ 12,000 جنيه", "ينفع اجيب جاكيت ب ٨٠٠", "يمديني أشتري جوال بـ 3000 ريال", "لو جبت تلاجة بسعر 15000", "هل اقدر اخد شنطة ب 500 دلوقتي"],
  restock: ["معايا 500 أجيب ايه للبيت؟", "معي ٢٠٠ ريال وش اشتري للبيت", "عندي 1000 جنيه اجيب ايه للبيت", "معايا 300 ايه اجيب للبيت", "اجيب ايه للبيت ب 400", "معي 150 ايش اشتري للبيت"],
  store_link: ["هاتلي لينك كارفور", "ابعتلي لينك كارفور مصر", "عايز رابط نون", "لينك موقع امازون؟", "أبي رابط جرير", "لا كارفور مصر مش تركيا"],
  intend: ["ناوي أشتري غسالة", "عايز أشتري لابتوب ب 20000 جنيه"],
  receipt: ["فين فاتورة الصيدلية؟", "وين فاتورة الكهربا", "فين إيصال صيدلية النور", "فين وصل الغاز"],
};

Deno.test("Egyptian and Gulf phrasings of every kind", () => {
  for (const [kind, phrases] of Object.entries(PHRASES)) {
    for (const p of phrases) assertEquals(parseAsk(p)?.kind, kind, p);
  }
});

// The app's own ready sentences (chat suggestions, category page, pantry): a button must never cost a model call.
Deno.test("the app's buttons are answered by the system", () => {
  for (
    const p of [
      "اقترح وصفة من الثلاجة", "حلّل مصاريفي الشهر ده", "إيه اللي ناقصني أشتريه؟", "أوفّر أكتر إزاي الشهر ده؟", "اكتشف اشتراكاتي", "حلل مصاريفي",
      "اقترح وجبة", "كام فاضل في الميزانية؟", "حلل صرفي على المطاعم", "توقّع مصاريف الشهر الجاي", "اقترح وجبة للغداء", "هل وضعي المالي آمن؟",
      "صرفت كام الشهر ده؟", "أطبخ إيه من اللي عندي؟",
    ]
  ) assert(parseAsk(p), p);
});

Deno.test("near misses stay with the model", () => {
  for (
    const p of [
      "مراتي صرفت كام", "ليه فاضل كام بس", "قولي اوفر منين الشهر ده", "الجنيه هينزل تاني", "سلام",
      "فاضل كام وصرفت كام", "فاضل كام؟ وصرفت كام؟", "مش عايز اعرف فاضل كام", "عندي مواعيد ايه الأسبوع الجاي",
      "ادوية ماما ايه", "العربية بكام", "الجو في دبي ايه", "لو اشتريت عربية", "اقدر اشتري غسالة ب 9000 ولا استنى",
      "لو صرفت 150 كل يوم يبقى في الشهر كام", "معايا 500", "المرتب نزل", "تمام سجلها", "شكرا بس الرقم غلط",
      "عندنا ضيوف بكرة وعايزين نطبخ ايه", "الدهب هيغلى ولا يرخص", "وجبة صحية سريعة", "عندي ديون كام شهر", "عندي دوا قد ايه",
    ]
  ) assertEquals(parseAsk(p), null, p);
});

const snap = (over: Record<string, unknown> = {}) => ({
  currency: "EGP", country: "EG", available: 3200, remaining: 4700, committed: 1500, spent: 5300, dailyAllowanceLeft: 320,
  byCategory: { "البقالة": 2100, "المطاعم": 900, "المواصلات": 400 },
  cycle: { start_day: 25, cycle_start: "2029-12-25", cycle_end: "2030-01-25", days_left: 10, timezone: "UTC" },
  now_local: { date: "2030-01-15", time_zone: "Africa/Cairo" },
  obligations: [{ title: "الإيجار", amount: 1500, next_due: "2030-01-20" }],
  upcoming: [], debts: [], shopping_list_pending: [], stock: [], appointments: [], medicines: [], weather: null,
  data_errors: [], ...over,
});
const ask = (message: string, facts: Partial<AskFacts> = {}) => answerAsk(parseAsk(message)!, { snap: snap(), ...facts });

Deno.test("replies say the numbers of the facts", () => {
  assertStringIncludes(ask("فاضل كام")!, "3,200 جنيه");
  assertStringIncludes(ask("فاضل كام")!, "4,700 جنيه");
  assertStringIncludes(ask("صرفت كام")!, "5,300 جنيه");
  assertStringIncludes(ask("صرفت كام على الأكل")!, "3,000 جنيه");
  assertStringIncludes(ask("أكتر حاجة بصرف عليها ايه")!, "البقالة بـ 2,100 جنيه");
  assertStringIncludes(ask("أقدر أصرف كام في اليوم")!, "320 جنيه");
  assertStringIncludes(ask("المرتب امتى")!, "25 يناير، يعني بعد 10 أيام");
  assertStringIncludes(ask("ايه اللي عليا ادفعه")!, "الإيجار: 1,500 جنيه");
});

Deno.test("a missing fact is null, and zero is said only when the fact is zero", () => {
  const without = (over: Record<string, unknown>, message: string) => assertEquals(ask(message, { snap: snap(over) }), null, message);
  without({ spent: undefined }, "صرفت كام");
  without({ byCategory: {} }, "صرفت كام على الأكل");
  without({ byCategory: {} }, "أكتر حاجة بصرف عليها ايه");
  without({ dailyAllowanceLeft: null }, "أقدر أصرف كام في اليوم");
  without({ cycle: { start_day: null, cycle_end: "2030-02-01", days_left: 17 } }, "المرتب امتى");
  without({ obligations: [] }, "ايه اللي عليا ادفعه");
  without({ debts: undefined }, "عليا ديون قد ايه");
  without({}, "عندي اشتراكات ايه");
  without({}, "عندنا وقت؟");
  without({ stock: [{ name: "رز", qty: 0, daysLeft: 0 }] }, "عندنا رز");
  without({ stock: undefined }, "ايه اللي قرب يخلص");
  without({}, "ادويتي ايه");
  without({}, "الجو عامل ايه بكرة");
  without({ data_errors: [{ source: "x" }] }, "فاضل كام");
  assertEquals(ask("فاضل كام", { minor: true }), null);
  assertStringIncludes(ask("فاضل كام", { snap: snap({ available: null, remaining: null }) })!, "رصيدك لسه مش محدد");
  assertStringIncludes(ask("عندنا لبن؟")!, "ضيف لبن للقايمة");
  assertStringIncludes(ask("ايه اللي قرب يخلص")!, "المخزن لسه فاضي");
  assertStringIncludes(ask("ايه اللي قرب يخلص", { snap: snap({ stock: [{ name: "رز", qty: 3, daysLeft: 9 }, { name: "ملح", qty: 1, daysLeft: null }] }) })!, "فيه 1 صنف");
  assertStringIncludes(ask("صرفت كام", { snap: snap({ spent: 0 }) })!, "0 جنيه");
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
  assertStringIncludes(ask("عندنا زيت؟", { snap: s })!, "خلص");
  assertStringIncludes(ask("ايه اللي قرب يخلص", { snap: s })!, "الزيت");
  const meds = ask("ادويتي ايه", { snap: s })!;
  assertStringIncludes(meds, "دوا الضغط: 09:00");
  assert(!meds.includes("ماما"));
  assertStringIncludes(ask("عندي مواعيد ايه بكرة", { snap: s })!, "دكتور");
  assertStringIncludes(ask("عندي مواعيد ايه النهارده", { snap: s })!, "مفيش");
  assertStringIncludes(ask("هتمطر بكرة", { snap: s })!, "مفيش مطر متوقع");
  const gold = ask("الدهب عيار 21 بكام", { quotes: [{ karat: "21", price: 6120, currency: "EGP", source: "العين", samples: 3 }] })!;
  assertStringIncludes(gold.split(".")[0], "6,120 جنيه حسب العين");
  assertEquals(ask("الدهب عيار 24 بكام", { quotes: [] }), null);
  assertEquals(ask("تمام", { openQuestion: true }), null);
  assertEquals(ask("تمام", { openQuestion: null }), null);
  assert(ask("تمام", { openQuestion: false }));
  assertStringIncludes(ask("صباح الخير", { snap: snap({ obligations: [{ title: "النت", amount: 450, next_due: "2030-01-17" }] }) })!, "النت");
});

const ledger = (opening: number) => ({
  as_of: "2030-01-15", horizon_days: 11, opening_balance: opening, daily_burn: 100, pace_days: 28, cycle_end: "2030-01-25",
  event_days: [{ date: "2030-01-20", events: [{ kind: "obligation", title: "الإيجار", amount: -1500 }] }],
});

Deno.test("enough until payday: yes, short before a bill, salary day unknown", () => {
  const yes = ask("الفلوس هتكفي", { ledger: ledger(4000) })!;
  assertStringIncludes(yes, "أيوه");
  assertStringIncludes(yes, "الإيجار");
  // 9 days before payday: 2000 - 900 - 1500 = -400, and (2000 - 1500) / 9 = 55 a day.
  const no = ask("الفلوس هتكفي", { ledger: ledger(2000) })!;
  assertStringIncludes(no, "هتقصر 400 جنيه");
  assertStringIncludes(no, "55 جنيه في اليوم");
  const month = ask("الفلوس هتكفي", { ledger: ledger(4000), snap: snap({ cycle: { start_day: null, cycle_end: "2030-01-25" } }) })!;
  assertStringIncludes(month, "لآخر الشهر");
  assertEquals(ask("الفلوس هتكفي", { ledger: null }), null);
  assertEquals(ask("الفلوس هتكفي", { ledger: { ...ledger(4000), daily_burn: 0 } }), null);
});

Deno.test("can I buy it", () => {
  assertStringIncludes(ask("اقدر اشتري غسالة ب 1000", { ledger: ledger(4000) })!, "أيوه تقدر");
  const tight = ask("اقدر اشتري غسالة ب 2600", { ledger: ledger(4000) })!;
  assertStringIncludes(tight, "غسالة");
  assertStringIncludes(tight, "الإيجار (1,500 جنيه)");
  assertStringIncludes(tight, "بعد القبض يوم 25 يناير");
  assertStringIncludes(ask("اقدر اشتري غسالة ب 100", { ledger: ledger(2000) })!, "من غير الشرا");
});

Deno.test("restock text loses the model's asides, and an error is null", () => {
  const text = "الميزانية: 500 جنيه.\nضروري مادخلش في الفلوس (قوله بوضوح):\n- رز — 80 جنيه";
  assertEquals(ask("معايا 500 اجيب ايه للبيت", { restock: text }), "الميزانية: 500 جنيه.\nضروري مادخلش في الفلوس:\n- رز — 80 جنيه");
  assertEquals(ask("معايا 500 اجيب ايه للبيت", { restock: "مفيش حاجة مستحقة — قول للعميل كده." }), null);
});

Deno.test("money questions join the bills, the days left and the last cycle", () => {
  const left = ask("فاضل كام")!;
  assertStringIncludes(left, "1,500 جنيه محجوز لالتزامات جاية، أولها الإيجار يوم 20 يناير");
  assertStringIncludes(left, "10 أيام على آخر الدورة، يعني حوالي 320 جنيه في اليوم");
  assertStringIncludes(ask("فاضل كام", { snap: snap({ available: -300, remaining: 1200 }) })!, "ناقص 300 جنيه");
  assertStringIncludes(ask("ايه اللي عليا ادفعه")!, "والباقي معاك 4,700 جنيه يغطيهم");
  const window = { now: { total: 5300, byCategory: { "المطاعم": 900 } }, before: { total: 4500, byCategory: { "المطاعم": 500 } } };
  assertStringIncludes(ask("صرفت كام", { window })!, "أعلى بـ 800 جنيه من نفس الأيام");
  // The budget counts from the day the balance was set; the comparison counts the cycle. Different totals = no comparison.
  assert(!ask("صرفت كام", { window: { ...window, now: { ...window.now, total: 9000 } } })!.includes("نفس الأيام"));
  assertStringIncludes(ask("صرفت كام على المطاعم", { window })!, "أعلى بـ 400 جنيه");
  const compared = ask("الشهر ده صرفت أكتر من اللي فات؟", { window })!;
  assertStringIncludes(compared, "ونفس الأيام من الدورة اللي فاتت 4,500 جنيه");
  assertStringIncludes(compared, "أكتر زيادة: المطاعم، أعلى بـ 400 جنيه");
  assertStringIncludes(ask("قارن بالشهر اللي فات", { window: { now: window.now, before: { total: 0, byCategory: {} } } })!, "مش متسجلة عندي كاملة");
  assertEquals(ask("قارن بالشهر اللي فات", { window: null }), null);
});

Deno.test("analysis and saving end in a next step, never in a bill", () => {
  const window = {
    now: { total: 5300, byCategory: { "الفواتير": 3000, "المطاعم": 900, "المواصلات": 400 } },
    before: { total: 4500, byCategory: { "الفواتير": 1000, "المطاعم": 500, "المواصلات": 400 } },
  };
  const report = ask("حلّل مصاريفي الشهر ده", { window, ledger: ledger(4000) })!;
  assertStringIncludes(report, "صرفت 5,300 جنيه في 22 يوم");
  assertStringIncludes(report, "الفلوس هتكفي لحد المرتب");
  assertStringIncludes(report, "الخطوة الجاية: لو المطاعم رجعت لمستواها اللي فات، توفّر حوالي 400 جنيه");
  assertStringIncludes(ask("حلل مصاريفي", { window, ledger: ledger(2000) })!, "الخطوة الجاية: خلي صرفك 55 جنيه في اليوم بدل 100 جنيه");
  const save = ask("أوفّر أكتر إزاي الشهر ده؟", { window })!;
  assertStringIncludes(save, "المطاعم: 900 جنيه، أعلى بـ 400 جنيه");
  assert(!save.includes("الفواتير"));
  // Nothing rose: 15% off the biggest flexible ones for the 10 days left. 900 / 22 * 10 * 0.15 = 61.
  assertStringIncludes(ask("ازاي اوفر", { window: { now: window.now, before: window.now } })!, "المطاعم: لو قلّلت 15% في الأيام الباقية توفّر حوالي 61 جنيه");
});

Deno.test("the forecast counts daily spending and the bills of each month", () => {
  const far = {
    ...ledger(4000), horizon_days: 41,
    event_days: [
      { date: "2030-01-20", events: [{ kind: "obligation", title: "الإيجار", amount: -1500 }] },
      { date: "2030-02-20", events: [{ kind: "obligation", title: "الإيجار", amount: -1500 }] },
    ],
  };
  const next = ask("توقّع مصاريف الشهر الجاي", { ledger: far })!;
  assertStringIncludes(next.split("\n")[0], "الشهر الجاي متوقع حوالي 4,500 جنيه: 3,000 جنيه مصروف يومي (100 جنيه في اليوم)، و1,500 جنيه التزامات (الإيجار 1,500 جنيه)");
  // 5300 spent + 10 days at 100 + the rent.
  assertStringIncludes(ask("متوقع اصرف كام الشهر ده؟", { ledger: far })!.split("\n")[0], "الدورة دي هتقفل على حوالي 7,800 جنيه");
  // A horizon that stops before next month's bills says nothing about next month.
  assertEquals(ask("توقّع مصاريف الشهر الجاي", { ledger: ledger(4000) }), null);
  assertStringIncludes(ask("متوقع اصرف كام الشهر ده؟", { ledger: ledger(4000) })!, "7,800 جنيه");
  // The old function's pace was a ratio: without pace_days nothing is forecast from it.
  assertEquals(ask("الفلوس هتكفي", { ledger: { ...ledger(4000), pace_days: undefined } }), null);
  assertStringIncludes(ask("الفلوس هتكفي", { ledger: { ...ledger(4000), pace_days: 3 } })!, "تقدير أول من صرف 3 أيام");
});

Deno.test("periods, folding and the last cycle use the account's own days", () => {
  // 2030-01-15 is a Tuesday: the week began on Saturday the 12th.
  assertEquals(periodRange("this_week", "2030-01-15", "2029-12-25"), { from: "2030-01-12", to: "2030-01-16" });
  assertEquals(periodRange("last_week", "2030-01-15", "2029-12-25"), { from: "2030-01-05", to: "2030-01-12" });
  assertEquals(periodRange("yesterday", "2030-01-01", "2029-12-25"), { from: "2029-12-31", to: "2030-01-01" });
  assertEquals(periodRange("last_month", "2030-03-31", "2030-03-31"), { from: "2030-02-28", to: "2030-03-31" });
  assertEquals(sameDaysBefore("2029-12-25", "2030-01-15"), { from: "2029-11-25", to: "2029-12-17" });
  const row = (created_at: string, amount: number, category: string | null = "المطاعم"): AskSpendRow => ({ created_at, amount, category });
  // 22:30 UTC on the 14th is already the 15th in Cairo.
  const rows = [row("2030-01-14T22:30:00Z", 50), row("2030-01-14T12:00:00Z", 30, null)];
  assertEquals(foldSpend(rows, "Africa/Cairo", "2030-01-15", "2030-01-16"), { total: 50, byCategory: { "المطاعم": 50 } });
  assertEquals(foldSpend(rows, "UTC", "2030-01-14", "2030-01-15"), { total: 80, byCategory: { "المطاعم": 50, "أخرى": 30 } });
  const history = [row("2029-11-26T10:00:00Z", 100), row("2029-12-20T10:00:00Z", 900), row("2030-01-02T10:00:00Z", 70)];
  const w = cycleWindow(history, "UTC", "2029-12-25", "2030-01-15");
  assertEquals([w.now.total, w.before.total], [70, 100]);
  // Joined on the 10th of December: that cycle is not a yardstick.
  assertEquals(cycleWindow([row("2029-12-10T10:00:00Z", 400), ...history.slice(2)], "UTC", "2029-12-25", "2030-01-15").before.total, 0);
  const said = ask("صرفت كام الأسبوع اللي فات", { period: { total: 640, byCategory: { "البقالة": 640 }, from: "2030-01-05", to: "2030-01-12" } })!;
  assertStringIncludes(said, "صرفت 640 جنيه الأسبوع اللي فات (من 5 يناير لـ 11 يناير)");
  assertStringIncludes(ask("صرفت كام امبارح", { period: { total: 0, byCategory: {}, from: "2030-01-14", to: "2030-01-15" } })!, "مفيش مصاريف متسجلة امبارح");
  assertEquals(ask("صرفت كام امبارح", { period: null }), null);
});

Deno.test("rates, recipes, brands of one product and what a spend leaves", () => {
  const rate = { rate: 53.9, updatedAt: "2030-01-15T04:40:00Z", to: "EGP" };
  assertStringIncludes(ask("الدولار بكام", { rate })!, "الدولار بـ 53.9 جنيه تقريباً، حسب آخر تحديث يوم 15 يناير");
  assertStringIncludes(ask("100 دولار بكام", { rate })!, "100 دولار بـ 5,390 جنيه");
  assertEquals(ask("الدولار بكام", { rate: null }), null);
  const dishes = "شيف زاد: يلا\nوصفات شيف زاد (اعرض من دول بس):\n1. مكرونة — مكتملة من المخزون · 20 دقيقة\nلو العميل عاوز الخطوات";
  assertEquals(ask("اقترح وصفة من الثلاجة", { recipes: dishes })!.split("\n").slice(0, 2), ["من اللي عندك في البيت:", "1. مكرونة — مكتملة من المخزون · 20 دقيقة"]);
  assertEquals(ask("اقترح وصفة من الثلاجة", { recipes: "شيف زاد مش متاح دلوقتي" }), null);
  const water = snap({ stock: [{ name: "ماء إيلان", qty: 2, unit: "زجاجة" }, { name: "صافي مياه معدنية 1.5 لتر", qty: 3, unit: "زجاجة" }, { name: "كرتونة ماية", qty: 1, unit: "كرتونة" }] });
  assertStringIncludes(ask("عندي مية قد إيه؟", { snap: water })!, "عندك 6 عبوات مية");
  const rice = snap({ stock: [{ name: "رز", qty: 2, unit: "كيلو" }, { name: "رز بسمتي", qty: 1, unit: "كيس" }] });
  assert(!ask("عندنا رز؟", { snap: rice })!.includes("3"));
  const list = snap({ shopping_list_pending: ["لبن"], stock: [{ name: "لبن جهينة", qty: 0, daysLeft: 0 }, { name: "زيت", qty: 1, daysLeft: 1 }] });
  assertStringIncludes(ask("قايمة التسوق", { snap: list })!, "وقرب يخلص ومش في القايمة: زيت.");
  assertStringIncludes(ask("ايه اللي قرب يخلص", { snap: list })!, "- لبن جهينة: خلص أو على وشك (في القايمة)");
  const state = { currency: "EGP", country: "EG", available: 3150, remaining: 4650, committed: 1500, spent: 5350, daily_allowance_left: 315.4, by_category: {}, committed_items: [], cycle_start: "2029-12-25", cycle_end: "2030-01-25", days_left: 10, timezone: "UTC" };
  assertEquals(leftAfter(moneySnap(state)), "المتاح معاك بقى 3,150 جنيه، حوالي 315 جنيه في اليوم لحد آخر الدورة.");
  assertStringIncludes(leftAfter(moneySnap({ ...state, available: -200 }))!, "أكبر من اللي معاك بـ 200 جنيه");
  assertEquals(leftAfter(moneySnap({ ...state, available: null })), null);
  assertStringIncludes(answerAsk({ kind: "money_left" }, { snap: moneySnap(state) })!, "المتاح معاك 3,150 جنيه.");
});

Deno.test("spent this cycle is one figure in every answer, whatever day the balance was set on", () => {
  // 5,000 set 38 days ago, pay day eight days ago, 1,000 spent since.
  const state = {
    currency: "EGP", country: "EG", available: -1000, remaining: -1000, committed: 0, spent: 6000, by_category: { البقالة: 6000 }, committed_items: [],
    cycle_spent: 1000, cycle_income: 0, cycle_by_category: { البقالة: 1000 }, cycle_start: "2030-01-05", cycle_end: "2030-02-05", days_left: 23, timezone: "UTC",
  };
  const spend = (day: string, amount: number): AskSpendRow => ({ amount, category: "البقالة", created_at: `${day}T12:00:00Z` });
  const snap = { ...moneySnap(state), now_local: { date: "2030-01-13", hour: 12 } } as AskFacts["snap"];
  const facts: AskFacts = { snap, window: cycleWindow([spend("2029-12-20", 5000), spend("2030-01-10", 1000)], "UTC", "2030-01-05", "2030-01-13") };
  for (const kind of ["spent", "top_category", "analyze"] as const) {
    const said = answerAsk({ kind }, facts)!;
    assertStringIncludes(said, "1,000 جنيه", kind);
    assert(!said.includes("6,000"), said);
  }
  // A server without the new fields still answers.
  assertEquals(moneySnap({ ...state, cycle_spent: undefined }).spent, 6000);
});

Deno.test("«ايه الناقص» names what the pantry card names: none left or two days, else the threshold", () => {
  const stock = [
    { name: "سكر", qty: 6, daysLeft: 14, confidence: "known", threshold: 7 },
    { name: "لبن", qty: 6, daysLeft: 0, confidence: "known", threshold: null },
    // A general guess and a purchase cycle are not the home's rate: the threshold decides.
    { name: "ملح", qty: 1, daysLeft: 20, confidence: "prior", threshold: 2 },
    { name: "شاي", qty: 1, daysLeft: 1, confidence: "cycle", threshold: null },
    { name: "رنجة", qty: 0, daysLeft: null, restockMode: "occasional" },
  ];
  const said = ask("ايه ناقص في البيت", { snap: snap({ stock }) })!;
  assertStringIncludes(said, "- لبن");
  assertStringIncludes(said, "- ملح: الكمية قليلة");
  for (const not of ["سكر", "شاي", "رنجة"]) assert(!said.includes(not), said);
});

// Live 1/1: «فين فاتورة الصيدلية؟» looked at today only and missed the payment of 29/12.
Deno.test("«فين فاتورة الصيدلية» finds the latest matching payment and names its day", () => {
  assertEquals(parseAsk("فين فاتورة الصيدلية؟"), { kind: "receipt", word: "صيدليه" });
  assertEquals(parseAsk("فين فاتورة الصيدلية بتاعة امبارح"), null);
  assertEquals(parseAsk("فين فاتورة النهارده"), null);
  const receipts: AskSpendRow[] = [
    { amount: 90, category: "صحة", title: "صيدلية العزبي", created_at: "2026-12-10T10:00:00Z" },
    { amount: 250, category: "صحة", title: "صيدلية النور", created_at: "2026-12-29T10:00:00Z" },
    { amount: 40, category: "مطاعم", title: "قهوة", created_at: "2026-12-31T10:00:00Z" },
  ];
  const said = ask("فين فاتورة الصيدلية؟", { snap: snap(), receipts })!;
  assertStringIncludes(said, "250");
  assertStringIncludes(said, "29 ديسمبر");
  assertEquals(ask("فين فاتورة الغسالة", { snap: snap(), receipts }), null);
});
