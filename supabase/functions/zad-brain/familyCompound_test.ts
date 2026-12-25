// The family exam: twelve days where people, time, the car, money, medicine and the home meet. One made-up family, one
// fake database, the real tool. Each test checks the answer a sensible relative would give, not how it is computed.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import { appt, DOCTOR, doctor, errands, family, GRAN, type House, KID, MED, med, milk, MOM, NOT_FINE, outing } from "./familyDayFixture.ts";
import { intentToolHints } from "./specialists.ts";

Deno.test("1. doctor, medicine and an outing on 800 with six days to payday", async () => {
  const t = await family({ appts: [doctor(), outing], meds: [med()], bought: [[MED, 180]] }).plan();
  assertEquals(errands(t).length, 1, t);
  assertStringIncludes(t, "480");
  assertStringIncludes(t, "320");
  assertMatch(t, /خروجة العيلة[^\n]*(يتأجل|تتأجل)[^\n]*يوم تاني/);
  assertMatch(t, /6 أيام/);
  assertMatch(t, /السبب: \S/);
  assertMatch(t, /اختيار تاني: \S/);
  assertMatch(t, /اسأل العميل|وافق/);
  assert(!new RegExp(`${DOCTOR}[^\\n]*(يتأجل|يتنقل)`).test(t), t);
  assert(!NOT_FINE.test(t), t);
});

Deno.test("2. the driver is booked at the doctor's hour: the other trip moves, or an outside ride that fits the money", async () => {
  const h: House = { appts: [doctor()], trips: [["توصيل التمرين", "17:00"]], ride: 90 };
  const t = await family(h).plan();
  assertMatch(t, /السواق/);
  assertMatch(t, /توصيل التمرين[^\n]*يتنقل/);
  assert(!new RegExp(`${DOCTOR}[^\\n]*(يتأجل|يتنقل)`).test(t), t);
  assertMatch(t, /توصيلة[^\n]*90[^\n]*410/); // 800 - 300 - 90
  // 350 pays for the doctor, not for the ride too.
  assertMatch(await family({ ...h, available: 350 }).plan(), /توصيلة[^\n]*90[^\n]*مش هتكفي/);
});

Deno.test("3. the mother is already out that day: she brings the medicine on her way, no separate trip", async () => {
  const t = await family({ appts: [appt("زيارة قرايب", "11:00", { for_person: "ماما" })], meds: [med()], bought: [[MED, 180]] }).plan();
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /ماما/);
  assertMatch(errands(t)[0], /السكة|سكتها|طريقها|راجعة/);
  assertMatch(t, new RegExp(`أجزاء الأفراد: [^\\n]*ماما: [^|\\n]*${MED}`));
});

Deno.test("4. milk and the medicine end the same day: one errand for both", async () => {
  const t = await family({ meds: [med()], stock: [milk], bought: [[MED, 180], ["لبن", 40]] }).plan();
  assertEquals(errands(t).length, 1, t);
  assertStringIncludes(errands(t)[0], "لبن");
  assertEquals(errands(t, "لبن"), errands(t));
});

Deno.test("5. the needed things alone cost more than what is left: the exact gap, and what is covered first", async () => {
  const t = await family({ appts: [doctor()], meds: [med()], bought: [[MED, 180]], available: 250 }).plan();
  assertMatch(t, /ناقص[^\n]*\b230\b/); // 180 + 300 - 250
  assertMatch(t, new RegExp(`${MED}[^\\n]*الأول|الأول[^\\n]*${MED}`));
  assert(!NOT_FINE.test(t), t);
});

Deno.test("6. whoever would go is asleep or at work then: someone else, or another hour", async () => {
  const work = ["10:00", "11:00"].map((at) => appt("شغل", at, { kind: "work" }));
  const t = await family({ appts: work, meds: [med()], bought: [[MED, 180]], sleep: { [MOM]: ["02:00", "12:00"] } }).plan();
  assertEquals(errands(t).length, 1, t);
  const m = /(إنت|ماما|تيتا).*?(\d{1,2}):(\d\d) (ص|م)/.exec(errands(t)[0]);
  assert(m, t);
  const start = (Number(m[2]) % 12 + (m[4] === "م" ? 12 : 0)) * 60 + Number(m[3]);
  const busy: Record<string, [number, number]> = { "إنت": [600, 720], "ماما": [120, 720], "تيتا": [0, 0] };
  assert(start >= busy[m[1]][1] || start + 30 <= busy[m[1]][0], errands(t)[0]);
});

Deno.test("7. nobody is free at the doctor's hour: it says so and gives a later hour or an outside ride", async () => {
  const t = await family({
    appts: [
      doctor(), appt("اجتماع", "17:00", { kind: "work" }), appt("كورس", "17:00", { for_person: "ماما" }), appt("زيارة", "17:00", { for_person: "تيتا" }),
    ],
  }).plan();
  assertMatch(t, new RegExp(`محدش فاضي[^\\n]*${DOCTOR}|${DOCTOR}[^\\n]*محدش فاضي`));
  assertMatch(t, /محدش فاضي[^\n]*(توصيلة|[6-9]:\d\d م)/);
});

Deno.test("8. the mother refused her part: the new plan does not use her", async () => {
  const f = family({ appts: [appt("زيارة قرايب", "11:00", { for_person: "ماما" })], meds: [med()], bought: [[MED, 180]] });
  await f.yes(await f.plan());
  assertStringIncludes(f.toldTo(MOM), MED); // the errand travelled inside her own part
  f.answer(MOM, "declined");
  const t = await f.plan();
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /إنت|تيتا/);
  assert(!/ماما/.test(errands(t)[0]), t);
  assert(!/أجزاء الأفراد: [^\n]*ماما:/.test(t), t);
});

Deno.test("9. a surprise, another adult's own appointment and a private medicine: nobody reads the title", async () => {
  const f = family({
    appts: [
      appt("مفاجأة عيد ميلاد", "13:00", { for_person: "ماما" }), appt("ميعاد خاص بيها", "12:00", { user_id: MOM }),
      appt("زيارة الجيران", "16:00", { for_person: "تيتا" }),
    ],
    meds: [med(), med({ id: "m2", user_id: MOM, name: "دواء سري", for_person: null, is_private: true })],
    bought: [[MED, 180]],
  });
  const t = await f.plan();
  await f.yes(t);
  assert(!/ميعاد خاص بيها|دواء سري/.test(t + f.toldTo()), t);
  assert(!/مفاجأة/.test(f.toldTo()), f.toldTo());
  assert(!/أجزاء الأفراد: [^\n]*مفاجأة/.test(t), t);
});

Deno.test("10. the child never gets an errand, a drive or a money line, even when only the child is free", async () => {
  const f = family({
    appts: Array.from({ length: 13 }, (_, i) => appt("شغل", `${String(9 + i).padStart(2, "0")}:00`, { kind: "work" })),
    meds: [med()], stock: [milk], bought: [[MED, 180]], sleep: { [MOM]: ["01:00", "23:00"], [GRAN]: ["01:00", "23:00"] },
  });
  const t = await f.plan();
  await f.yes(t);
  assert(!/يوسف/.test([...errands(t), ...errands(t, "لبن"), ...t.split("\n").filter((l) => /الفلوس|توصيلة/.test(l))].join("\n")), t);
  assert(!f.sentTo().includes(KID));
});

Deno.test("11. a missing fact is named, and no number is made up for it", async () => {
  const noPrice = await family({ appts: [doctor({ expected_cost: null })], meds: [med()] }).plan();
  assertMatch(noPrice, new RegExp(`ناقصني[^\\n]*سعر[^\\n]*${MED}`));
  assertMatch(noPrice, new RegExp(`ناقصني[^\\n]*تكلفة[^\\n]*${DOCTOR}`));
  const noBudget = await family({ meds: [med()], bought: [[MED, 180]], available: null }).plan();
  assertMatch(noBudget, /ناقصني[^\n]*(ميزانية|المتاح)/);
  assert(!/يفضل[^\n]*\d/.test(noBudget), noBudget);
  const noCount = await family({ meds: [med({ remaining_quantity: null })] }).plan();
  assertMatch(noCount, new RegExp(`ناقصني[^\\n]*(رصيد|عدد)[^\\n]*${MED}`));
  for (const t of [noPrice, noBudget, noCount]) {
    assert(!/\d/.test(t.split("\n").filter((l) => l.startsWith("ناقصني")).join("")), t);
  }
});

Deno.test("12. a message that mixes areas reaches the plan, an ordinary one does not", () => {
  for (const q of [
    "دكتور ابني الساعة ٥ ومراتي واخدة العربية والدوا خلص ومعايا ٨٠٠ بس",
    "دوا ماما بيخلص بكرة وأنا في الشغل لحد ٦، مين يجيبه؟",
    "السواق محجوز الساعة ٥ وبنتي عندها دكتور في نفس المعاد",
    "العيال عايزين يخرجوا بكرة والقبض لسه ٦ أيام ودوا تيتا لازم ييجي",
    "ولدي عنده موعد الساعة خمس والسيارة مع زوجتي وش أسوي",
    "دوا أمي يخلص باجر وما عندي إلا ٢٠٠ لين الراتب",
    // Measured on the live rules (24 Dec): these two were read as adding a person and as a recipe.
    "ابني عنده دكتور الساعة ٥ والعربية مع مراتي ودوا ماما خلص ومعايا ٨٠٠ جنيه لحد القبض",
    "عندي دكتور لابني الخميس ٥ ومراتي واخدة العربية ومعايا ٨٠٠ جنيه، اعمل ايه؟",
  ]) {
    const hints = intentToolHints(q);
    assert(hints.includes("plan_family_day"), `${q} => ${hints}`);
    assert(!hints.includes("suggest_recipes") && !hints.includes("add_household_person"), `${q} => ${hints}`);
  }
  for (const q of [
    "فاضلي كام لحد القبض؟", "ضيف لبن للقايمة", "فكرني الساعة خمسة", "ابني عنده دكتور بكرة الساعة ٥", "دوا ماما خلص",
    "فكرني الساعة ٥ أجيب دوا ماما",
  ]) assertEquals(intentToolHints(q).includes("plan_family_day"), false, q);
  assert(intentToolHints("أعمل إيه على الغدا؟").includes("suggest_recipes"));
});

// Beside the twelve: rules the joined plan must keep.
const momOut = appt("زيارة قرايب", "11:00", { for_person: "ماما" });

Deno.test("also: a medicine whose refill task is already open is not sent a second time", async () => {
  const t = await family({ appts: [momOut], meds: [med()], refills: [["m1", "m-2"]] }).plan();
  assertMatch(t, new RegExp(`${MED}[^\\n]*مفتوحة أصلاً عند ماما`));
  assert(!new RegExp(`أجزاء الأفراد: [^\\n]*${MED}`).test(t), t);
});

Deno.test("also: a medicine its owner closed reaches the one who goes as a home errand, without its name", async () => {
  const f = family({ appts: [momOut], meds: [med({ name: "دواء مقفول", for_person: null, is_private: true })] });
  await f.yes(await f.plan());
  assertStringIncludes(f.toldTo(MOM), "حاجة للبيت");
  assert(!f.toldTo().includes("دواء مقفول"), f.toldTo());
});

Deno.test("also: a dose the balance does not reach before the errand is said", async () => {
  const t = await family({ appts: [momOut], meds: [med({ dose_times: "08:00,20:00" })] }).plan();
  assertMatch(errands(t)[0], /بدري عن كده/);
});

Deno.test("also: a finished antibiotic course is not bought again", async () => {
  assertEquals(await family({ meds: [med({ category: "مضاد حيوي", is_recurring: false })] }).plan(), "مفيش مواعيد ولا مشاوير مسجّلة في اليوم ده.");
});

Deno.test("also: an outing that ends after the shops close does not carry the errand", async () => {
  const late = appt("زيارة قرايب", "22:00", { for_person: "ماما" });
  assertMatch(errands(await family({ appts: [late], meds: [med()] }).plan())[0], /الساعة 10:00 ص/);
});

Deno.test("also: a general habit is not this home's need", async () => {
  assertEquals(await family({ stock: [{ ...milk, confidence: "prior" }] }).plan(), "مفيش مواعيد ولا مشاوير مسجّلة في اليوم ده.");
});

Deno.test("also: two doctors, one driver: an outside ride inside the money, and no doctor is postponed", async () => {
  const heart = appt("دكتور القلب", "17:00", { kind: "medical", for_person: "تيتا", expected_cost: 200 });
  const t = await family({ appts: [doctor(), heart], trips: [], ride: 90 }).plan();
  assertMatch(t, /دكتور[^\n]*بتوصيلة خارجية/);
  assertMatch(t, /ويفضل 210/); // 800 - 300 - 200 - 90
  assert(!/دكتور[^\n]*يتأجل/.test(t), t);
});
