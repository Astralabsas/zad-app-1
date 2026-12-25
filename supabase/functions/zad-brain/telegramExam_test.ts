// «تلجرام أعمى ومابينفذش: نوايا وتنبؤ وإرسال وتعديل» (المالك ٢٥/١٢). أغلب كلامه ده بيوصل والذكاء المجاني خلصان،
// فالجمل دي لازم النظام يفهمها لوحده، والعقل الاحتياطي لازم يشوف البيت.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { appointmentMove, oneExpense, parseFastPath } from "./fastPath.ts";
import { answerAsk, moneySnap, parseAsk } from "./systemAnswers.ts";
import { compactSnapshotForGroq } from "./groqPrompt.ts";

const NOW = { date: "2026-12-25", time: "10:00", utc_offset: "+02:00" };

Deno.test("sending: the customer's words go to one named person", () => {
  for (const [said, to, text] of [
    ["قول لمراتي إني هتأخر ساعة", "مراتي", "هتأخر ساعة"],
    ["ابعت لأحمد إن الأكل جاهز", "أحمد", "الأكل جاهز"],
    ["بلّغ ماما إني وصلت", "ماما", "وصلت"],
    ["قولي لبابا إننا في الطريق", "بابا", "إننا في الطريق"],
    ["ابعت رسالة للعيلة إن الغدا الساعة ٣", "العيلة", "الغدا الساعة 3"],
    ["خبر أم أحمد إنها وحشتني", "أم أحمد", "إنها وحشتني"],
  ]) assertEquals(parseFastPath(said), { kind: "relay", to, text }, said);
});

Deno.test("not a message to pass on: the model keeps it", () => {
  for (const said of [
    "قول لي إن شاء الله خير", "قولي إن الجو حلو", "ابعت لأحمد ٥٠٠ جنيه", "ابعت لأحمد إن معاه 500 جنيه عندي",
    "قول لماما إني هتأخر وسجل ٥٠ قهوة", "قول للدكتور إني هتأخر", "ابعت لأحمد يجيب عيش", "أقول لماما إيه؟",
    "قول لمراتي إني هتأخر ولا لأ؟", "فكرني أقول لماما إني جاي",
  ]) assert(parseFastPath(said)?.kind !== "relay", said);
});

Deno.test("editing an expense: the last one, the wrong amount, or the one named", () => {
  assertEquals(parseFastPath("خلي آخر مصروف ٦٠"), { kind: "edit_expense", amount: 60, title: null, was: null });
  assertEquals(parseFastPath("عدّل آخر مصروف لـ 60 جنيه"), { kind: "edit_expense", amount: 60, title: null, was: null });
  assertEquals(parseFastPath("لا قصدي ٦٠ مش ٥٠"), { kind: "edit_expense", amount: 60, title: null, was: 50 });
  assertEquals(parseFastPath("غيّر مصروف القهوة ل٦٠"), { kind: "edit_expense", amount: 60, title: "القهوه", was: null });
  for (const no of ["عدل مصروف امبارح ل60", "خلي الميزانية 5000", "عدل كل المصاريف 60", "خلي آخر مصروف 60 و80"]) {
    assert(parseFastPath(no)?.kind !== "edit_expense", no);
  }
  const rows = [
    { title: "مرتب", amount: 9000, kind: "income" }, { title: "قهوة", amount: 50, kind: "expense" },
    { title: "بنزين", amount: 300, kind: "expense" }, { title: "بنزين", amount: 200, kind: "expense" },
  ];
  assertEquals(oneExpense({ title: null, was: null }, rows)?.title, "قهوة");
  assertEquals(oneExpense({ title: "القهوه", was: null }, rows)?.amount, 50);
  assertEquals(oneExpense({ title: null, was: 300 }, rows)?.amount, 300);
  assertEquals(oneExpense({ title: "البنزين", was: null }, rows), null, "two of them: ask, never guess");
  assertEquals(oneExpense({ title: null, was: 70 }, rows), null);
});

const appts = [
  { id: "a", title: "دكتور الأسنان", starts_at: "2026-12-27T15:00:00Z", recurrence: "once" },
  { id: "b", title: "اجتماع المدرسة", starts_at: "2026-12-26T08:00:00Z", recurrence: "once" },
  { id: "c", title: "النادي", starts_at: "2026-12-26T16:00:00Z", recurrence: "weekly" },
];
const move = (said: string, rows = appts) => {
  const i = parseFastPath(said);
  assert(i?.kind === "move_appointment", said);
  const m = appointmentMove(i, rows, NOW);
  return m && [m.row.id, m.starts_at];
};

Deno.test("moving an appointment: the right one, on the right day and half of the day", () => {
  assertEquals(move("أجّل ميعاد الدكتور لبكرة الساعة ٧ بالليل"), ["a", "2026-12-26T17:00:00.000Z"]);
  assertEquals(move("غيّر ميعاد الدكتور للساعة ٧"), ["a", "2026-12-27T17:00:00.000Z"], "its own day, still the evening");
  assertEquals(move("خلي ميعاد اجتماع المدرسة الساعة 9 ونص"), ["b", "2026-12-26T07:30:00.000Z"], "a morning one stays in the morning");
  assertEquals(move("عدل ميعاد الدكتور النهارده الساعة 14"), ["a", "2026-12-25T12:00:00.000Z"]);
  assertEquals(move("غير الميعاد للساعة ٧", [appts[0]])?.[0], "a");
  assertEquals(move("غير الميعاد للساعة ٧"), null, "three of them");
  assertEquals(move("غير ميعاد النادي الساعة ٨ بالليل"), null, "a repeating one is asked about");
  assertEquals(move("غير ميعاد الدكتور النهارده الساعة ٧ الصبح"), null, "already past");
  for (const no of ["أجّل ميعاد الدكتور", "أجّل ميعاد الدكتور للخميس الساعة ٧", "ميعاد الدكتور الساعة كام"]) assertEquals(parseFastPath(no), null, no);
});

const money = moneySnap({
  timezone: "Africa/Cairo", currency: "EGP", country: "EG", available: 4000, remaining: 5000, committed: 1000, spent: 2000,
  cycle_start: "2026-12-01", cycle_end: "2027-01-01", days_left: 7, daily_allowance_left: 500, committed_items: [], by_category: {},
});

Deno.test("an intention is kept, and promised only once it was", () => {
  assertEquals(parseAsk("ناوي أشتري غسالة"), { kind: "intend", item: "غسالة", amount: null });
  assertEquals(parseAsk("عايز أشتري لابتوب ب 20000 جنيه"), { kind: "intend", item: "لابتوب", amount: 20000 });
  for (const no of ["عايز أشتري لبن", "مش ناوي أشتري غسالة", "ناوي أشتري هدية", "ناوي أشتري غسالة وتلاجة", "ناوي أسافر"]) {
    assert(parseAsk(no)?.kind !== "intend", no);
  }
  const ask = parseAsk("ناوي أشتري غسالة")!;
  assert(answerAsk(ask, { snap: money, intentSaved: true })?.includes("هدوّرلك على عرض"));
  assertEquals(answerAsk(ask, { snap: money, intentSaved: false }), null);
});

Deno.test("the end of the month is asked in more than one way", () => {
  for (const said of ["هيبقى معايا كام آخر الشهر؟", "هكمل الشهر؟", "هيفضل كام لآخر الشهر", "هعدي الشهر ده؟"]) {
    assertEquals(parseAsk(said)?.kind, "enough", said);
  }
});

Deno.test("the backup model sees the home, what it remembers and the goals, and nobody's balance or id", () => {
  const seen = compactSnapshotForGroq({
    household_members: [{ id: "h1", name: "يوسف", relation: "son", kind: "child" }],
    family: {
      members: [{ member_id: "m1", user_id: "u1", alias: "منى", role: "parent", balance: 900 }],
      chores: [{ title: "رمي الزبالة", done: false }, { title: "قديمة", done: true }],
      requests: [{ from: "منى", text: "هات عيش" }],
    },
    relations: [{ name: "منى", relation: "wife", label: "مراتي" }],
    memory: [{ id: "n1", scope: "x", note: "بيحب القهوة سادة" }],
    life_goals: [{ title: "عمرة", target: 50000, done: 12000 }],
  });
  assertEquals(seen.people_at_home, [{ name: "يوسف", is: "son" }, { name: "منى", role: "parent", on_zad: true, is: "مراتي" }]);
  assertEquals(seen.open_chores, [{ title: "رمي الزبالة" }]);
  assertEquals(seen.remembered, ["بيحب القهوة سادة"]);
  const text = JSON.stringify(seen);
  assert(text.includes("هات عيش") && text.includes("عمرة"));
  for (const hidden of ["m1", "u1", "h1", "n1", "900"]) assert(!text.includes(hidden), hidden);
});
