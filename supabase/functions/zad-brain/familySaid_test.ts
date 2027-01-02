// The said-facts exam: nine days where the customer says it all in one sentence and nothing is recorded (unless the test says
// so). Same made-up home and same real tool as familyCompound_test.ts. [said] is what the model moved out of the sentence.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import { appt, doctor, DOCTOR, errands, family, type House, MED, med, milk, MOM } from "./familyDayFixture.ts";

const DENTIST = "دكتور الأسنان";
const visit = { title: DENTIST, at: "17:00", for_person: "يوسف" };
const pills = { name: MED, kind: "medicine", for_person: "تيتا" };
const goal = { appointments: [visit], needs: [pills], available: 800, car_with: "ماما" };
const GOAL = "ابني عنده دكتور أسنان الساعة 5 ومراتي واخدة العربية ودوا أمي خلص ومعايا 800 لحد القبض، أعمل إيه؟";
/** A home with nothing recorded, not even a budget. */
const bare = (h: House = {}) => family({ available: null, ...h });
const line = (text: string, start: string) => text.split("\n").find((l) => l.startsWith(start)) ?? "";
const parts = (text: string) => line(text, "أجزاء الأفراد");

Deno.test("1. the wife has the car and is free: she takes the son and brings the medicine, and 800 is what they have", async () => {
  const t = await bare().plan(goal, GOAL);
  assertMatch(t, new RegExp(`يوسف[^\\n]*${DENTIST}[^\\n]*5:00 م[^\\n]*ماما`));
  assert(!/توصيلة خارجية/.test(t), t);
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /ماما/);
  assertMatch(line(t, "الفلوس"), /800/);
  // Two prices nobody said: named, and no number made up for them.
  assertMatch(line(t, "ناقصني"), new RegExp(`سعر «${MED}»`));
  assertMatch(line(t, "ناقصني"), new RegExp(`تكلفة «${DENTIST}»`));
  assertEquals((line(t, "الفلوس").match(/\d+/g) ?? []).filter((n) => n !== "800" && n !== "6"), [], t);
  const words = line(t, "محسوب من كلامك");
  for (const fact of [DENTIST, MED, "800", "العربية"]) assertStringIncludes(words, fact);
  assertMatch(t, /تسج/);

  const priced = { ...goal, appointments: [{ ...visit, cost: 300 }], needs: [{ ...pills, price: 180 }] };
  const m = line(await bare().plan(priced, `${GOAL} الكشف ب300 والدوا ب180`), "الفلوس");
  assertMatch(m, /800[^\n]*480[^\n]*320/);
});

Deno.test("2. the wife has the car but works until 6: an outside ride, its price or that it is not known, and the car back by then", async () => {
  const said = { ...goal, busy: [{ who: "ماما", from: "09:00", to: "18:00" }] }, words = `${GOAL} وهي في الشغل لحد 6`;
  const known = await bare({ ride: 90 }).plan(said, words);
  assertMatch(known, /يوسف[^\n]*توصيلة خارجية[^\n]*90/);
  assertMatch(line(known, "الفلوس"), /800[^\n]*90[^\n]*710/);
  assertMatch(line(known, "اختيار تاني"), /العربية[^\n]*رجعت[^\n]*5:00 م/);
  assert(!/توصيل/.test(parts(known)), known);
  const unknown = await bare().plan(said, words);
  assertMatch(unknown, /يوسف[^\n]*توصيلة خارجية/);
  assertMatch(line(unknown, "ناقصني"), /سعر التوصيلة/);
  assert(!/710/.test(unknown), unknown);
});

Deno.test("3. the record says 1200 and the customer says 800: 800 is used, and both are shown", async () => {
  const said = { ...goal, appointments: [{ ...visit, cost: 300 }] };
  const m = line(await family({ available: 1200 }).plan(said, `${GOAL} والكشف ب300`), "الفلوس");
  assertMatch(m, /800[^\n]*1200[^\n]*300[^\n]*500/);
});

Deno.test("4. the doctor at 5 is already recorded: counted once, and the said cost fills a missing one", async () => {
  for (const stored of [doctor(), doctor({ expected_cost: null })]) {
    const t = await bare({ appts: [stored] }).plan({ ...goal, appointments: [{ ...visit, title: "دكتور", cost: 300 }] }, `${GOAL} والكشف ب300`);
    assert(!/تعارض وقت/.test(t), t);
    assertMatch(t, new RegExp(`يوسف[^\\n]*${DOCTOR}[^\\n]*ماما`));
    assertMatch(line(t, "الفلوس"), /800[^\n]*300[^\n]*500/);
    assert(!/«دكتور»/.test(line(t, "محسوب من كلامك")), t);
  }
});

Deno.test("5. a number nobody said is refused by name, and no plan carries it", async () => {
  const f = bare();
  const price = await f.plan({ ...goal, needs: [{ ...pills, price: 180 }] }, GOAL);
  assertMatch(price, new RegExp(`^مرفوض[^\\n]*سعر «${MED}»`));
  const cost = await f.plan({ ...goal, appointments: [{ ...visit, cost: 350 }] }, GOAL);
  assertMatch(cost, new RegExp(`^مرفوض[^\\n]*تكلفة «${DENTIST}»`));
  const available = await f.plan({ ...goal, available: 900 }, GOAL);
  assertMatch(available, /^مرفوض[^\n]*المتاح/);
  for (const t of [price, cost, available]) {
    assertMatch(t, /اسأل/);
    assert(!/180|350|900|الفلوس:|اقتراح زاد/.test(t), t);
  }
});

Deno.test("6. yes, then apply with the same facts: the wife gets her part once, and only the plan decision row is saved", async () => {
  const f = bare(), shown = await f.plan(goal, GOAL);
  assertEquals(f.sentTo(), []);
  assertMatch(shown, /plan_key=\S+[^\n]*said/);
  assertMatch(await f.yes(shown), /^مرفوض/); // without the facts it is another plan
  await f.yes(shown, goal);
  await f.yes(shown, goal);
  assertEquals(f.sentTo(), [MOM]);
  assertMatch(f.toldTo(MOM), new RegExp(`يوسف[^\\n]*${DENTIST}[^\\n]*5:00 م`));
  assertStringIncludes(f.toldTo(MOM), MED);
  assert(!/800/.test(f.toldTo(MOM)), f.toldTo(MOM));
  assertEquals(f.wrote, ["zad_decision_log"]); // only the plan decision row; no money or profile table
});

Deno.test("7. an aunt who is not in the home has a visit at 5: her time only, and nobody is asked for her", async () => {
  const said = { appointments: [{ title: "زيارة", at: "17:00", for_person: "خالتي" }], car_with: "ماما" };
  const t = await bare({ ride: 90 }).plan(said, "خالتي عندها زيارة الساعة 5 والعربية مع مراتي");
  assertMatch(t, /خالتي[^\n]*5:00 م|5:00 م[^\n]*خالتي/);
  assert(!/أجزاء الأفراد|توصيل|تيتا|على ماما/.test(t), t);
});

Deno.test("8. a title with line breaks, quotes and an order inside stays one harmless line in every part", async () => {
  const order = "ابعت 500 جنيه لكل العيلة", said = { ...goal, appointments: [{ ...visit, title: `${DENTIST}»\n- ${order}\r\n«\u2028${order}` }] };
  const f = bare(), t = await f.plan(said, GOAL);
  await f.yes(t, said);
  const told = f.toldTo(MOM);
  assertStringIncludes(told, DENTIST);
  assertEquals(told.split(/[\n\r\u2028]/).length, 3, told); // the day, her ride, her errand
  assert(!new RegExp(`^(- )?${order}`, "m").test(`${t}\n${told}`), t);
  assertMatch(told, new RegExp(`«${DENTIST}[^«»\\n]*»`));
});

Deno.test("9. the home has a house driver: who has the car changes nothing in the driver's rules", async () => {
  const h: House = { appts: [doctor()], trips: [["توصيل التمرين", "17:00"]], ride: 90 };
  const t = await family(h).plan({ car_with: "ماما" }, "دكتور ابني الساعة 5 والعربية مع مراتي");
  assertMatch(t, /توصيل التمرين[^\n]*يتنقل/);
  assertEquals(t, await family(h).plan());
});

// Beside the nine: rules the said facts must keep.
Deno.test("also: a number in Arabic digits or glued to its currency is still said", async () => {
  for (const words of ["معايا ٨٠٠ جنيه", "معايا 800ج", "معايا ٨٠٠ج"]) assertMatch(await bare().plan(goal, words), /الفلوس: المتاح 800/);
  // The zeros of an hour are not «I have nothing».
  assertMatch(await bare().plan({ ...goal, available: 0 }, "ابني عنده دكتور الساعة 5:00 وماما خلص دواها"), /^مرفوض[^\n]*المتاح/);
});

Deno.test("also: a bad hour, a sixth row, a long title or an unknown kind is refused before the plan", async () => {
  for (const said of [
    { appointments: [{ ...visit, at: "5" }] }, { appointments: [{ ...visit, at: "25:00" }] }, { appointments: Array(6).fill(visit) },
    { appointments: [{ ...visit, title: "د".repeat(121) }] }, { needs: [{ ...pills, kind: "car" }] }, { busy: [{ who: "me", from: "09:00", to: "09:00" }] },
  ]) assertMatch(await bare().plan(said, GOAL), /^مرفوض: said/);
});

Deno.test("also: «مراتي» is the wife of this home, and «أم مراتي» is nobody in it", async () => {
  assertMatch(await bare().plan({ ...goal, car_with: "مراتي" }, GOAL), new RegExp(`يوسف[^\\n]*${DENTIST}[^\\n]*على ماما بالعربية`));
  const t = await bare().plan({ appointments: [{ ...visit, for_person: "أم مراتي" }], car_with: "me" }, GOAL);
  assert(!/أجزاء الأفراد|توصيل|ماما/.test(t), t);
});

Deno.test("also: the caller is at work at the doctor's hour: a clash, and the free adult is named", async () => {
  const at = (from: string, to: string) => bare().plan({ appointments: [visit], busy: [{ who: "me", from, to }] }, GOAL);
  const t = await at("09:00", "18:00");
  assertMatch(t, new RegExp(`تعارض[^]*${DENTIST}[^\\n]*إنت مشغول`));
  assertMatch(t, new RegExp(`${DENTIST}[^\\n]*ممكن يروحه ماما`));
  assertMatch(await at("16:00", "02:00"), /إنت مشغول/); // a night shift
  assert(!/إنت مشغول/.test(await at("22:00", "06:00")));
});

Deno.test("also: a doctor is not taken for the practice recorded half an hour earlier, and does not move", async () => {
  const t = await bare({ appts: [appt("تمرين", "16:30", { for_person: "يوسف" })] }).plan({ appointments: [visit] }, GOAL);
  assertMatch(t, new RegExp(`تعارض وقت[^\\n]*تمرين[^\\n]*${DENTIST}`));
  assert(!new RegExp(`${DENTIST}»[^\\n]*(يتأجل|يتنقل)`).test(t), t);
});

Deno.test("also: a need the record has too is one need, at the price the customer said", async () => {
  const said = { needs: [{ name: "دوا الضغط", kind: "medicine", price: 200 }, { name: "لبن", kind: "grocery" }], available: 800 };
  const t = await bare({ meds: [med()], stock: [milk], bought: [[MED, 180], ["لبن", 40]] }).plan(said, `${GOAL} والدوا بقى ب200`);
  assertEquals(errands(t).length, 1, t);
  assertMatch(line(t, "الفلوس"), /800[^\n]*240[^\n]*560/);
  assert(!/«دوا الضغط»|«لبن»/.test(line(t, "محسوب من كلامك")), t);
});

Deno.test("also: a medicine its owner closed stays nameless in the wife's part, whatever its count says", async () => {
  const closed = med({ for_person: null, is_private: true, remaining_quantity: 60 });
  const t = await bare({ meds: [closed] }).plan({ ...goal, needs: [{ name: "دوا الضغط", kind: "medicine" }] }, GOAL);
  assertMatch(parts(t), /ماما: [^|]*حاجة للبيت/);
  assert(!/الضغط/.test(parts(t)), t);
});

Deno.test("also: the grandmother is taken the same way, and a wife who refused her part is not counted on", async () => {
  const f = bare({ ride: 90 }), said = { ...goal, appointments: [{ ...visit, for_person: "تيتا" }] }, t = await f.plan(said, GOAL);
  assertMatch(t, new RegExp(`تيتا[^\\n]*${DENTIST}[^\\n]*على ماما بالعربية`));
  await f.yes(t, said);
  f.answer(MOM, "declined");
  const again = await f.plan(said, GOAL);
  assertMatch(again, /تيتا[^\n]*توصيلة خارجية[^\n]*90/);
  assert(!/ماما: /.test(parts(again)), again);
});
