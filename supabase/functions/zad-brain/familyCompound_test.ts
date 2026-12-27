// The family exam: fourteen days where people, time, the car, money, medicine and the home meet. One made-up family, one
// fake database, the real tool. Each test checks the answer a sensible relative would give, not how it is computed.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import { appt, DAD, day, DOCTOR, doctor, errands, family, GRAN, type House, KID, MED, med, milk, MOM, NOT_FINE, outing } from "./familyDayFixture.ts";
import { intentToolHints } from "./specialists.ts";

const SCHOOL = "اجتماع أولياء الأمور";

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

/** The father's trip in the only car, the son's school meeting inside it, the gran's doctor, the mother's medicine, and an outing. */
const crowded: House = {
  appts: [
    appt("مشوار شغل", "09:30", { kind: "work" }), appt(SCHOOL, "10:00", { for_person: "يوسف" }),
    doctor({ title: "دكتور القلب", starts_at: `${day}T13:00:00+02:00`, for_person: "تيتا", expected_cost: 500 }), outing,
  ],
  meds: [med({ for_person: "ماما" })], bought: [[MED, 320]], ride: 120, available: 1000,
};
const mine = { car_with: "أنا" };

Deno.test("13. who goes, the hour, the car and the money are one decision, and it changes with what changed", async () => {
  const f = family(crowded), t = await f.plan(mine);
  // The mother has nothing at ten: the school's hour stays, and the medicine is on her way back.
  assertMatch(t, new RegExp(`${SCHOOL}»[^\\n]*ماما[^\\n]*10:00 ص`));
  assert(!new RegExp(`- «${SCHOOL}» يتنقل`).test(t), t);
  assertMatch(errands(t)[0], /ماما/);
  assertMatch(t, /1000[^\n]*940[^\n]*60/);
  // The other way is said with what it changes: later, and without the ride.
  assertMatch(t, new RegExp(`لو ماينفعش: «${SCHOOL}» ينتقل لـ11:00 ص، وأوفر بـ120`));

  // Less money: the hour the car is back, and no ride is paid.
  const poor = await family({ ...crowded, available: 700 }).plan(mine);
  assertMatch(poor, new RegExp(`- «${SCHOOL}» يتنقل لـ11:00 ص`));
  assertMatch(poor, new RegExp(`${SCHOOL}[^\\n]*11:00 ص عليك إنت بالعربية`));
  assert(!/توصيلة/.test(poor), poor);
  assertMatch(poor, /ناقص 120/);

  // She says no: nobody counts on her, and an ill gran is not sent in her place.
  await f.yes(t, mine);
  assertMatch(f.toldTo(MOM), new RegExp(`«${SCHOOL}» مع يوسف الساعة 10:00 ص`));
  assert(!/1000|940/.test(f.toldTo()), f.toldTo());
  f.answer(MOM, "declined");
  const again = await f.plan(mine);
  assertMatch(again, new RegExp(`- «${SCHOOL}» يتنقل لـ11:00 ص`));
  assert(!/ماما: /.test(again.split("\n").find((l) => l.startsWith("أجزاء الأفراد")) ?? ""), again);
});

Deno.test("14. the child's doctor at the hour of the caller's work: nobody's work is put off while another adult can go", async () => {
  const at = { appts: [appt("اجتماع", "17:00", { kind: "work" }), doctor()] };
  const t = await family(at).plan();
  assertMatch(t, new RegExp(`«${DOCTOR}» ممكن يروحه ماما`));
  assert(!/- «اجتماع» يتأجل/.test(t), t);
  // The same when the caller only said they are busy then.
  const said = { busy: [{ who: "أنا", from: "16:00", to: "20:00" }] }, busy = family({ appts: [doctor()] });
  await busy.yes(await busy.plan(said, "أنا مشغول من 4 لـ 8"), said);
  assertMatch(busy.toldTo(MOM), new RegExp(`«${DOCTOR}» مع يوسف الساعة 5:00 م`));
  // A surprise for the child is told to nobody, so it is not given to anybody.
  const party = await family({ appts: [appt("اجتماع", "17:00", { kind: "work" }), appt("مفاجأة عيد ميلاد", "17:00", { for_person: "يوسف" })] }).plan();
  assert(!/أجزاء الأفراد: [^\n]*مفاجأة/.test(party), party);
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

Deno.test("15. shared adult appointment blocks that hour without leaking its title", async () => {
  const work = ["10:00", "11:00", "12:00"].map((at) => appt("شغل", at, { kind: "work" }));
  const momSecret = appt("مقابلة شغل سرية", "10:00", { user_id: MOM });
  const f = family({
    appts: [...work, momSecret], meds: [med()], bought: [[MED, 180]],
    sleep: { [MOM]: ["01:00", "08:00"], [GRAN]: ["01:00", "23:00"] },
  });
  const t = await f.plan();
  await f.yes(t);
  const e = errands(t);
  assertEquals(e.length, 1, t);
  assert(!/ماما[^\n]*10:00 ص/.test(e[0]), e[0]);
  assertMatch(e[0], /ماما[^\n]*11:00 ص/);
  assert(!/مقابلة شغل سرية/.test(t + f.toldTo()), t);
});

Deno.test("16. answered agent_ask reply blocks hours or full day for that day only without leaking the reply", async () => {
  const work = ["10:00", "11:00", "12:00", "13:00", "14:00"].map((at) => appt("شغل", at, { kind: "work" }));
  const askedAt = new Date(Date.now() - 3_600_000).toISOString();
  const f = family({
    appts: work, meds: [med()], bought: [[MED, 180]],
    sleep: { [GRAN]: ["01:00", "23:00"] },
    asks: [{
      handoff_kind: "agent_ask", from_user_id: DAD, to_user_id: MOM, status: "done",
      created_at: askedAt,
      payload: { question: "فاضية بكرة؟", answer: "مشغولة من 10 لـ 2 عشان مقابلة" },
    }],
  });
  const t = await f.plan();
  await f.yes(t);
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /ماما[^\n]*2:00 م/);
  assert(!/مقابلة/.test(t + f.toldTo()), t);

  // Today's refusal must NOT block tomorrow's plan.
  const fToday = family({
    appts: work, meds: [med()], bought: [[MED, 180]],
    sleep: { [GRAN]: ["01:00", "23:00"] },
    asks: [{
      handoff_kind: "agent_ask", from_user_id: DAD, to_user_id: MOM, status: "done",
      created_at: askedAt,
      payload: { question: "فاضية؟", answer: "لأ مش فاضية النهارده" },
    }],
  });
  const tToday = await fToday.plan();
  assertEquals(errands(tToday).length, 1, tToday);
  assertMatch(errands(tToday)[0], /ماما[^\n]*10:00 ص/);

  // Tomorrow's refusal DOES exclude MOM from tomorrow's plan.
  const fNo = family({
    appts: work, meds: [med()], bought: [[MED, 180]],
    sleep: { [GRAN]: ["01:00", "23:00"] },
    asks: [{
      handoff_kind: "agent_ask", from_user_id: DAD, to_user_id: MOM, status: "done",
      created_at: askedAt,
      payload: { question: "فاضية بكرة؟", answer: "لأ مش فاضية بكرة" },
    }],
  });
  const tNo = await fNo.plan();
  assertEquals(errands(tNo).length, 1, tNo);
  assert(!/ماما/.test(errands(tNo)[0]), errands(tNo)[0]);

  // Bare «لأ» to a non-availability question must NOT block MOM.
  const fMilk = family({
    appts: work, meds: [med()], bought: [[MED, 180]],
    sleep: { [GRAN]: ["01:00", "23:00"] },
    asks: [{
      handoff_kind: "agent_ask", from_user_id: DAD, to_user_id: MOM, status: "done",
      created_at: askedAt,
      payload: { question: "جبت اللبن بكرة؟", answer: "لأ" },
    }],
  });
  const tMilk = await fMilk.plan();
  assertEquals(errands(tMilk).length, 1, tMilk);
  assertMatch(errands(tMilk)[0], /ماما[^\n]*10:00 ص/);
});

Deno.test("17. open home matter enters the day plan as a need, with or without a repair visit", async () => {
  const fridge = {
    id: "hm1", user_id: DAD, family_id: "fam", scope: "home_matter:fridge",
    note: "التلاجة عطلانة من ٢٩ ديسمبر.", valid_from: "2026-12-29T06:00:00Z", valid_until: "2027-01-10T00:00:00Z",
    superseded_by: null, last_seen: "2026-12-29T06:00:00Z",
  };
  const emptyDay = await family({ memories: [fridge] }).plan();
  assertStringIncludes(emptyDay, "موضوع مفتوح في البيت: التلاجة عطلانة من 29 ديسمبر.");
  assertStringIncludes(emptyDay, "لسه مالوش ميعاد في خطة اليوم");

  const withDoc = await family({ appts: [doctor()], memories: [fridge] }).plan();
  assertStringIncludes(withDoc, "موضوع مفتوح في البيت: التلاجة عطلانة من 29 ديسمبر.");
  assertStringIncludes(withDoc, "لسه مالوش ميعاد في خطة اليوم");

  const withRepair = await family({ appts: [appt("فني التلاجة", "14:00")], memories: [fridge] }).plan();
  assertStringIncludes(withRepair, "موضوع مفتوح في البيت: التلاجة عطلانة من 29 ديسمبر.");
  assert(!withRepair.includes("لسه مالوش ميعاد في خطة اليوم"), withRepair);
});

Deno.test("18. 7-day confirmed errand load breaks ties and ignores agreed-but-unconfirmed rows", async () => {
  const twoDaysAgo = new Date(Date.now() - 2 * 86_400_000).toISOString();
  const t = await family({
    meds: [med()], bought: [[MED, 180]],
    pastErrands: [
      { handoff_kind: "errand", to_user_id: DAD, status: "done", done_at: twoDaysAgo },
      { handoff_kind: "errand", to_user_id: DAD, status: "done", done_at: twoDaysAgo },
      { handoff_kind: "errand", to_user_id: DAD, status: "done", done_at: twoDaysAgo },
      // Agreed-only (done_at null) for MOM must NOT count against her.
      { handoff_kind: "errand", to_user_id: MOM, status: "done", done_at: null },
      { handoff_kind: "errand", to_user_id: MOM, status: "accepted", done_at: null },
    ],
  }).plan();
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /ماما/);
  assertMatch(t, /السبب: [^\n]*كان عليك مشاوير أكتر الأسبوع ده، فالمشوار ده على ماما/);
});

Deno.test("19. two are out that day: milk may wait for whoever carried less, a medicine goes with the first one out", async () => {
  const done_at = new Date(Date.now() - 2 * 86_400_000).toISOString();
  const h: House = {
    appts: [appt("زيارة صاحب", "11:00"), appt("زيارة قرايب", "15:00", { for_person: "ماما" })], bought: [["لبن", 40], [MED, 180]],
    pastErrands: [1, 2, 3].map(() => ({ handoff_kind: "errand", to_user_id: DAD, status: "done", done_at })),
  };
  const milkDay = await family({ ...h, stock: [milk] }).plan(), medicineDay = await family({ ...h, meds: [med()] }).plan();
  assertMatch(errands(milkDay, "لبن")[0], /ماما/);
  assertStringIncludes(milkDay, "كان عليك مشاوير أكتر الأسبوع ده");
  assert(!/ماما/.test(errands(medicineDay)[0]), medicineDay);
  // The week did not decide it, so it is not given as the reason.
  assert(!medicineDay.includes("مشاوير أكتر"), medicineDay);
});

Deno.test("19. crowded day shows up to 3 ranked options with cost, time, and risk", async () => {
  const t = await family(crowded).plan(mine);
  assertStringIncludes(t, "الخطط بالترتيب:");
  assertMatch(t, /1\. .*\(الأرشح\) — التكلفة: \d+ EGP · الوقت: .* · المخاطرة: /);
  assertMatch(t, /2\. .* — التكلفة: \d+ EGP · الوقت: .* · المخاطرة: /);

  const solo = await family({
    appts: [doctor()],
    meds: [med()],
    bought: [[MED, 180]],
    sleep: { [MOM]: ["01:00", "23:00"], [GRAN]: ["01:00", "23:00"] },
  }).plan();
  assertStringIncludes(solo, "مفيش غير حل واحد متاح");
});

Deno.test("20. clinic is never moved, and school meeting shift asks the school and never auto-moves", async () => {
  // Clinic saved with kind="personal" is still fixed_critical and never moved.
  const clinicHouse = family({
    appts: [appt("عيادة العيون", "09:30", { kind: "personal", expected_cost: 200 }), appt("شغل", "09:30", { kind: "work" })],
  });
  const clinicPlan = await clinicHouse.plan();
  assert(!/«عيادة العيون» يتنقل|«عيادة العيون» يتأجل/.test(clinicPlan), clinicPlan);

  // School meeting shifted under tight money prints the external warning and apply never moves it.
  const schoolHouse = family({ ...crowded, available: 700 });
  const schoolPlan = await schoolHouse.plan(mine);
  assertStringIncludes(schoolPlan, `تنبيه: «${SCHOOL}» ميعاد جهة خارجية`);
  assertStringIncludes(schoolPlan, "اسأل الجهة الأول");
  await schoolHouse.yes(schoolPlan, mine);
  assert(!schoolHouse.did.some((d) => d.tool === "update_appointment" && String(d.input.appointment_id).includes(SCHOOL)), JSON.stringify(schoolHouse.did));
});

Deno.test("21. crowded day shows per-person decision impact without leaking surprises", async () => {
  const t = await family(crowded).plan(mine);
  assertStringIncludes(t, "أثر القرار على كل فرد:");
  assertStringIncludes(t, "- ماما:");
  assertStringIncludes(t, "- تيتا:");
  assertStringIncludes(t, "- إنت:");

  const surprisePlan = await family({
    appts: [appt("مفاجأة عيد ميلاد", "13:00", { for_person: "ماما" })],
    meds: [med({ name: "دواء سري", ownerId: MOM, user_id: MOM, for_person: null, is_private: true })],
  }).plan();
  assert(!/مفاجأة|دواء سري/.test(surprisePlan), surprisePlan);
});
