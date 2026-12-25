// What the day plan must not do: answer an emergency, count a fee twice, spoil a surprise, name a closed medicine, take an old
// number for today's, or read a yes to one question as a yes to a relative's. Same made-up home as familyCompound_test.ts.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import { appt, doctor, family, med, MOM } from "./familyDayFixture.ts";
import { yesToSomethingElse } from "./memoryFixWire.ts";
import { forcedHints, intentToolHints } from "./specialists.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");
const PLAN = "plan_family_day";
const hinted = (q: string) => intentToolHints(q).includes(PLAN);
const forced = (q: string) => forcedHints(q, intentToolHints(q)).includes(PLAN);

Deno.test("somebody hurt or ill now is never a day to plan", () => {
  for (const q of [
    "ابني بلع دوا جدته أكلم مين دكتور ولا إسعاف؟", "أمي وقعت في المستشفى ومحتاجة دوا بسرعة", "أبويا عمل حادثة بالعربية ومحتاج دكتور دلوقتي",
    "بنتي سخنة 39 واديتها الدوا الساعة 6، أديها تاني امتى؟", "ابني بلع دوا والدكتور قافل أعمل إيه؟", "بابا اتحجز في المستشفى والعلاج غالي معايا 2000 بس",
  ]) assertEquals(hinted(q), false, q);
});

Deno.test("two areas alone offer the plan and keep a first answer in words; a day to plan is asked for again", () => {
  for (const q of [
    "ابني اخد الدوا الساعة 8 خلاص", "اكتبلي رسالة لمدرسة ابني إنه عند الدكتور والدوا معاه", "ينفع ابني ياخد الدوا قبل التمرين؟",
    "مراتي اشترت دوا ب 250 من الصيدلية ومعايا 500 بس", "هو معاد دكتور ماما امتى؟", "بلعب مع ابني الساعة 5 والعربية تحت",
  ]) assertEquals(forced(q), false, q);
  for (const q of [
    "ابني عنده دكتور أسنان الساعة 5 ومراتي واخدة العربية ودوا أمي خلص ومعايا 800 لحد القبض، أعمل إيه؟",
    "ولدي عنده موعد بكرة الساعة 4 والسيارة خربانة وش أسوي؟", "دوا ماما بيخلص بكرة وأنا في الشغل لحد ٦، مين يجيبه؟",
    "السواق محجوز الساعة ٥ وبنتي عندها دكتور في نفس المعاد",
  ]) assertEquals(forced(q), true, q);
  assertEquals(forcedHints("هاي", ["add_shopping_item"]), ["add_shopping_item"]);
});

Deno.test("a recorded fee the budget already set aside is counted once", async () => {
  const m = (t: string) => t.split("\n").find((l) => l.startsWith("الفلوس")) ?? "";
  const t = await family({ appts: [doctor(), appt("خروجة العيلة", "19:30", { expected_cost: 250 })] }).plan();
  assertMatch(m(t), /800[^\n]*550[^\n]*250/);
  assert(!/يتأجل/.test(t), t);
});

Deno.test("a said surprise and a medicine said by its illness reach the one who goes as a home errand", async () => {
  const visit = { title: "دكتور الأسنان", at: "17:00", for_person: "يوسف" };
  for (const [need, words] of [
    [{ name: "تورتة عيد ميلاد ماما", kind: "grocery" }, "تورتة عيد ميلاد ماما"],
    [{ name: "دوا الاكتئاب", kind: "medicine" }, "ودوا الاكتئاب بتاعي خلص"],
    [{ name: "دوا المعدة", kind: "medicine" }, "ودوا المعدة بتاعي خلص"],
  ] as const) {
    const f = family({ available: null, meds: [med({ name: "سيبرالكس", for_person: null, is_private: true })] });
    const said = { appointments: [visit], needs: [need], car_with: "ماما" };
    const shown = await f.plan(said, `ابني عنده دكتور أسنان الساعة 5 ومراتي معاها العربية ${words}`);
    assertStringIncludes(shown, need.name);
    await f.yes(shown, said);
    assertStringIncludes(f.toldTo(MOM), "حاجة للبيت");
    assert(!f.toldTo().includes(need.name), f.toldTo());
  }
});

Deno.test("money said days ago, and an hour, are not amounts said now", async () => {
  const visit = { title: "دكتور الأسنان", at: "17:00", for_person: "يوسف" };
  const plan = (heard: string, said: Record<string, unknown>) =>
    family({ heard: [[heard, "معايا 800"]] }).plan({ appointments: [visit], ...said }, "ابني عنده دكتور أسنان بكرة الساعة 5");
  assertMatch(await plan("2026-12-26T10:00:00.000Z", { available: 800 }), /^مرفوض: العميل ماقالش الرقم ده: المتاح/);
  assert(!(await plan("2026-12-29T05:00:00.000Z", { available: 800 })).startsWith("مرفوض"));
  assertMatch(await plan("2026-12-29T05:00:00.000Z", { appointments: [{ ...visit, cost: 5 }] }), /^مرفوض: العميل ماقالش الرقم ده: تكلفة/);
});

Deno.test("a short yes to Zad's own question is no yes to what a relative asked", () => {
  const snap = { family: { agent_asks: [{ from: "ماما", question: "عنده مواعيد ايه بكرة؟" }], requests: [{ from: "ماما", text: "هات دوا الضغط" }] } };
  const bread = "ضفت اللبن للقايمة. تحب أضيف عيش كمان؟";
  for (const yes of ["أيوه", "تمام", "لا شكرا", "أيوه ضيف"]) assertEquals(yesToSomethingElse(yes, bread, snap), true, yes);
  for (const [said, asked] of [
    ["أيوه", "ماما سألت عن المواعيد: «عنده مواعيد ايه بكرة؟». أرد عليها باللي أعرفه؟"], ["أيوه", "سجلتها."], ["أيوه", ""],
    ["أيوه رد عليها", bread], ["مش هقدر", bread], ["قول لماما إن عندي دكتور بكرة الساعة خمسة", bread],
  ]) assertEquals(yesToSomethingElse(said, asked, snap), false, `${said} | ${asked}`);
});
