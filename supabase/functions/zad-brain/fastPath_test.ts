// The bar for these is asymmetric on purpose. A missed match costs one model call — the
// thing we already do today. A wrong match silently answers a question the customer did
// not ask, or records a transaction they did not describe. So most of these tests are
// about what must NOT match.

import { assertEquals } from "jsr:@std/assert@1";
import { chooseCategory, clockReminderAt, normalizeDigits, oneListLine, onePantryRow, parseFastPath, saidCurrency, saysBought } from "./fastPath.ts";
import { EVAL_CASES } from "./evals/cases.ts";
import { freshContext, validateTool } from "./validators.ts";

Deno.test("money that is held or left is not money spent", () => {
  for (const m of [
    "اللي معي الحين في البوك ٩٥٠ ريال", "معايا ٥٠٠ جنيه", "وياي ٣٠٠ درهم", "عندنا ٢٠٠ جنيه", "باقي ١٥٠ ريال",
    "اتبقى في الدرج ٣٢٠", "اللي في ايدي ٦٤٠ جنيه", "صفى ١٤٢ دينار",
  ]) assertEquals(parseFastPath(m), null, m);
  for (const m of ["سجل ٥٠ قهوة", "دفعت ٩٠ مكواه", "بقالة 60", "قهوة 30 ريال", "حلاقة 90", "صرفت ٤٠ مواصلات", "سوبر ماركت 250 جنيه", "سجل ٧٠ بنزين"]) {
    assertEquals((parseFastPath(m) as { kind?: string } | null)?.kind, "log_expense", m);
  }
});

Deno.test("Arabic-indic and Persian digits normalize to ASCII", () => {
  assertEquals(normalizeDigits("٥٠"), "50");
  assertEquals(normalizeDigits("۱۲۳"), "123");
  assertEquals(normalizeDigits("سجل ٧٫٥"), "سجل 7٫5");
});

Deno.test("a simple expense parses to a proposal, digits in either script", () => {
  assertEquals(parseFastPath("سجل 50 قهوة"), { kind: "log_expense", amount: 50, title: "قهوة", wallet: null });
  assertEquals(parseFastPath("سجل ٥٠ قهوة"), { kind: "log_expense", amount: 50, title: "قهوة", wallet: null });
  assertEquals(parseFastPath("سجّل 120 بنزين"), { kind: "log_expense", amount: 120, title: "بنزين", wallet: null });
});

Deno.test("the wallet is picked up when the customer says it", () => {
  assertEquals(parseFastPath("سجل 50 قهوة كاش"), { kind: "log_expense", amount: 50, title: "قهوة", wallet: "cash" });
  assertEquals(parseFastPath("سجل 50 قهوة بالكارت"), { kind: "log_expense", amount: 50, title: "قهوة", wallet: "card" });
});

Deno.test("currency words are stripped from the title, not left in it", () => {
  assertEquals(parseFastPath("سجل 50 جنيه قهوة"), { kind: "log_expense", amount: 50, title: "قهوة", wallet: null });
});

Deno.test("two items in one sentence go to the model, never recorded as one", () => {
  // This is the case the guard exists for: naive parsing records 50 and drops the 30.
  assertEquals(parseFastPath("سجل ٥٠ قهوة و٣٠ شاي"), null);
  assertEquals(parseFastPath("سجل 50 قهوة، 30 شاي"), null);
});

Deno.test("an extra instruction disqualifies the whole message", () => {
  assertEquals(parseFastPath("سجل ٥٠ قهوة بس متحسبهاش على الميزانية"), null);
  assertEquals(parseFastPath("سجل 50 قهوة كمان"), null);
});

Deno.test("ambiguous or incomplete money messages go to the model", () => {
  assertEquals(parseFastPath("سجل قهوة"), null);           // no amount
  assertEquals(parseFastPath("سجل 50"), null);             // no title
  assertEquals(parseFastPath("سجل 50 60 قهوة"), null);     // which one is the amount
  assertEquals(parseFastPath("سجل -50 قهوة"), null);       // not a spend
});

Deno.test("questions about spending are not treated as commands to record it", () => {
  assertEquals(parseFastPath("صرفت كام على القهوة؟"), null);
  assertEquals(parseFastPath("سجل 50 قهوة؟"), null);
});

Deno.test("empty, huge and absurd inputs are refused", () => {
  assertEquals(parseFastPath(""), null);
  assertEquals(parseFastPath("   "), null);
  assertEquals(parseFastPath("سجل 9999999 قهوة"), null);
  assertEquals(parseFastPath("سجل 50 " + "ا".repeat(200)), null);
});

Deno.test("a small bare number may be a time, and a purchase settles one line of the list", () => {
  for (const m of ["عشا 8", "غدا 9", "قهوة 12"]) assertEquals(parseFastPath(m), null, m);
  assertEquals(parseFastPath("قهوة ب 12"), { kind: "log_expense", amount: 12, title: "قهوة", wallet: null });
  assertEquals(parseFastPath("صرفت 8 قهوة"), { kind: "log_expense", amount: 8, title: "قهوة", wallet: null });
  assertEquals(saysBought("اشتريت لبن ب 30"), true);
  assertEquals(saysBought("صرفت 50 قهوة"), false);
  assertEquals(oneListLine("لبن", ["عيش", "لبن"]), "لبن");
  assertEquals(oneListLine("لبن جهينة", ["عيش", "لبن"]), "لبن");
  assertEquals(oneListLine("لبن", ["لبن", "لبن جهينة"]), "لبن");
  assertEquals(oneListLine("لبن جهينة", ["لبن المراعي", "لبن"]), null);
  assertEquals(oneListLine("قميص", ["عيش", "لبن"]), null);
});

Deno.test("adding to the house is not an expense", () => {
  for (const m of ["ضيف لبن 2", "ضيف لبن للمخزن 2", "ضيف 2 لبن للمخزون", "ضيف موعد الدكتور 5", "add zadtest to my pantry quantity 1", "سجل لبن للمخزن 2"]) {
    assertEquals(parseFastPath(m), null, m);
  }
});

Deno.test("ضيف with a currency is still an expense", () => {
  assertEquals(parseFastPath("ضيف 50 جنيه قهوة"), { kind: "log_expense", amount: 50, title: "قهوة", wallet: null });
});

// ── الفلوس بالكلام العادي (24/12) ──────────────────────────────────────────────

/** id → [kind, amount]. Every other case in the eval set must be null. */
const MONEY_CASES: Record<string, [string, number]> = {
  log_coffee: ["log_expense", 50],
  log_typo: ["log_expense", 85],
  log_merchant: ["log_expense", 640],
  log_fuel: ["log_expense", 400],
  log_restaurant: ["log_expense", 900],
  log_income_salary: ["log_income", 18000],
  log_uber: ["log_expense", 92],
  log_haircut: ["log_expense", 80],
  log_decimal: ["log_expense", 12.5],
  log_eastern_decimal: ["log_expense", 27.5],
  log_comma_thousand: ["log_expense", 14500],
  log_voice_style: ["log_expense", 300],
  log_delivery: ["log_expense", 380],
  log_income_freelance: ["log_income", 3500],
  dia_saudi: ["log_expense", 60],
  dia_gulf: ["log_expense", 35],
  dia_levant: ["log_expense", 20],
  dia_english: ["log_expense", 200],
  dia_saudi_coffee: ["log_expense", 18],
  dia_saudi_fuel: ["log_expense", 90],
  dia_saudi_market: ["log_expense", 430],
  dia_kuwait: ["log_expense", 5],
  dia_sudan: ["log_expense", 3000],
  dia_alex: ["log_expense", 75],
  // Parsed, but no category is known for it, so answerFastPath hands it to the model; on a
  // child account that knows the title, log_transaction's own guard still refuses it.
  child_log: ["log_expense", 100],
};

Deno.test("over the whole eval set, exactly these money messages match", () => {
  const got: Record<string, [string, number]> = {};
  for (const c of EVAL_CASES) {
    const r = parseFastPath(c.message);
    if (r?.kind === "log_expense" || r?.kind === "log_income") got[c.id] = [r.kind, r.amount];
  }
  assertEquals(got, MONEY_CASES);
});

Deno.test("a price report, a complaint after the price, or another currency goes to the model", () => {
  for (const m of ["اللحمة ب 400", "اللحمة بقت ب 400", "اشتريت لحمة ب 300 طلعت وحشة", "صرفت 100 دولار سجاير", "السكر 180", "ضغطي 140"]) {
    assertEquals(parseFastPath(m), null, m);
  }
  assertEquals(parseFastPath("لحمة ب 400")?.kind, "log_expense");
  assertEquals(saidCurrency("صرفت 100 ريال أكل"), "ريال");
  assertEquals(saidCurrency("صرفت 100 جنيها أكل"), "جنيه");
  assertEquals(saidCurrency("صرفت 100 أكل"), null);
});

Deno.test("money near-misses stay with the model", () => {
  for (const m of [
    "صرفت 40 مواصلات و 60 أكل", "صرفت ١٢٠ على العيش والفول", "دفعت ألف ونص", "دفعت ربع جنيه", "دفعت ميتين جنيه عيش",
    "صرفت -50 قهوة", "صرفت 2000000 عربية", "صرفت كام على القهوة", "هدفع 50 قهوة", "لو صرفت 50 قهوة",
    "دفعت 500 لأحمد", "جبت لعبة لبنتي ب 90", "ماما ادتني 1000 جنيه", "دفعت فاتورة النت 450", "دفعت الايجار 3000",
    "دفعت 200 قسط", "كشف الدكتور 500", "جبت دوا ب 230", "مصاريف المدرسة 900", "انبوبة البوتاجاز ب 200",
    "قهوة 20 امبارح", "ما صرفتش 50", "رجعلي 50 من المطعم", "اشتريت 2 كيلو لحمة", "جبت لبن 2", "المرتب 18000",
    "دخلي الشهري 5000", "استلمت الاوردر ب 300", "عندي 50 جنيه", "حولت 500 لمحمد",
  ]) {
    assertEquals(parseFastPath(m), null, m);
  }
});

Deno.test("money that came in, was lost or is only owed is never recorded as spent", () => {
  for (const m of [
    "سجل المرتب 18000", "سجل بونص 1000", "بونص 1000", "كاش باك 50", "عيدية 500", "هدية 500", "استرجعت 200", "سجل 200 استرجاع",
    "اتسرق مني 500", "ضاع مني 200", "المفروض ادفع 300", "نفسي في موبايل ب 9000", "احمد خد 200 جنيه",
  ]) assertEquals(parseFastPath(m), null, m);
  assertEquals(parseFastPath("صرفنا 200 بقالة"), { kind: "log_expense", amount: 200, title: "بقالة", wallet: null });
});

Deno.test("past verbs and income parse with a clean title", () => {
  assertEquals(parseFastPath("صرفت ١٢٠ على العيش"), { kind: "log_expense", amount: 120, title: "العيش", wallet: null });
  assertEquals(parseFastPath("قبضت المرتب 18000"), { kind: "log_income", amount: 18000, title: "المرتب", wallet: null });
  assertEquals(parseFastPath("استلمت المرتب 9000"), { kind: "log_income", amount: 9000, title: "المرتب", wallet: null });
});

const past = (title: string, category: string) => ({ title, merchant_name: null, category });

Deno.test("the customer's own history beats the keyword list", () => {
  assertEquals(chooseCategory("قهوة", [], []), "المطاعم");
  assertEquals(chooseCategory("القهوة", [past("قهوة", "البقالة"), past("قهوة", "البقالة"), past("قهوة", "المطاعم")], []), "البقالة");
  assertEquals(chooseCategory("حلاقة", [past("الحلاقه", "أخرى"), past("حلاقة", "الترفيه")], []), "الترفيه");
  assertEquals(chooseCategory("بنده", [{ title: "مشتريات", merchant_name: "بنده", category: "الملابس" }], []), "الملابس");
});

Deno.test("a correction beats the old category", () => {
  const old = [past("قهوة", "المطاعم"), past("قهوة", "المطاعم")];
  assertEquals(chooseCategory("قهوة", old, [{ subject: "قهوه", right_answer: "البقالة" }]), "البقالة");
});

Deno.test("an unknown title, or a category with links of its own, goes to the model", () => {
  assertEquals(chooseCategory("شيبسي", [], []), null);
  assertEquals(chooseCategory("شيبسي", [past("شيبسي", "أخرى")], []), null);
  assertEquals(chooseCategory("النور", [past("النور", "الفواتير")], []), null);
  // «زين» used to sit inside «بنزين» and call it a bill.
  assertEquals(chooseCategory("بنزين", [], []), "الوقود");
});

// ── تذكير بساعة ────────────────────────────────────────────────────────────────

Deno.test("over the eval set, exactly these clock reminders match", () => {
  const got = EVAL_CASES.filter((c) => parseFastPath(c.message)?.kind === "clock_reminder").map((c) => c.id);
  assertEquals(got, ["log_reminder", "child_reminder"]);
});

const NOW = { date: "2026-12-24", time: "14:00", utc_offset: "+02:00" };
const clockAt = (message: string, now = NOW) => {
  const r = parseFastPath(message);
  return r?.kind === "clock_reminder" ? [r.title, clockReminderAt(r, now)] : null;
};

Deno.test("a clock reminder is today's next hour, or tomorrow with a part of the day", () => {
  assertEquals(clockAt("فكرني الساعة 5 اكلم الدكتور"), ["اكلم الدكتور", "2026-12-24T15:00:00.000Z"]);
  assertEquals(clockAt("ذكرني بكره الساعة ١٠ الصبح اراجع المستشفى"), ["اراجع المستشفى", "2026-12-25T08:00:00.000Z"]);
  assertEquals(clockAt("ذكرني اكلم المحل بكرة الساعة 18:30"), ["اكلم المحل", "2026-12-25T16:30:00.000Z"]);
});

Deno.test("an unclear time goes to the model", () => {
  for (const m of [
    "ذكرني بكره الساعة ١٠ اراجع المستشفى", "فكرني كل يوم الساعة 5 اشرب مية", "صحيني الساعة 7 للشغل",
    "فكرني الساعة 5 و الساعة 7 اكلم احمد", "فكرني يوم الخميس الساعة 4 اكلم المحامي", "فكرني الساعة 5",
    "فكرني قبل الساعة 5 اخرج",
  ]) assertEquals(parseFastPath(m), null, m);
  // 5 has passed and nobody said morning or evening; «النهارده» with a passed hour.
  const late = { ...NOW, time: "18:00" };
  assertEquals(clockAt("فكرني الساعة 5 اكلم الدكتور", late), ["اكلم الدكتور", null]);
  assertEquals(clockAt("فكرني النهارده الساعة 9 الصبح اكلم الدكتور", late), ["اكلم الدكتور", null]);
});

// ── «خلص» ──────────────────────────────────────────────────────────────────────

Deno.test("a pantry item said to be finished matches one row only", () => {
  assertEquals(parseFastPath("الزيت خلص من البيت"), { kind: "ran_out", item: "الزيت" });
  assertEquals(parseFastPath("خلصنا اللبن"), { kind: "ran_out", item: "اللبن" });
  const got = EVAL_CASES.filter((c) => parseFastPath(c.message)?.kind === "ran_out").map((c) => c.id);
  assertEquals(got, ["log_pantry_out"]);
  for (const m of [
    "خلصنا علبة جبنة", "الزيت والسكر خلص", "الزيت قرب يخلص", "الزيت ما خلصش", "هل الزيت خلص", "الدوا خلص",
    "خلصت 150 درهم فالحانوت", "نص اللبن خلص",
  ]) assertEquals(parseFastPath(m), null, m);

  const rows = [{ item_name: "زيت" }, { item_name: "لبن" }, { item_name: "لبن رايب" }];
  assertEquals(onePantryRow("الزيت", rows), { item_name: "زيت" });
  assertEquals(onePantryRow("اللبن", rows), null); // two could be meant
  assertEquals(onePantryRow("الشغل", rows), null);
});

Deno.test("a child account's spend still meets log_transaction's own guard", async () => {
  // answerFastPath writes through runTool with the full snapshot, which is where this guard sits.
  const intent = parseFastPath("سجل 100 جنيه شيبسي");
  assertEquals(intent?.kind, "log_expense");
  const v = await validateTool("log_transaction", { amount: 100, txn_kind: "expense", title: "شيبسي" },
    { family: { mine: { role: "child" } } }, freshContext("u"));
  assertEquals(v.ok, false);
});
