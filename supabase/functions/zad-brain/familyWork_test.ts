import { assert, assertEquals } from "jsr:@std/assert@1";
import type { AskRow } from "./execAgentAsk.ts";
import { mayTakeOver, partsOf, reportsOn, standing, takesOver, workSaid } from "./familyWork.ts";

const N = ["فهد", "أبو فهد", "نورة", "سلمان", "أم فهد", "يوسف", "سلمى", "أبو يوسف", "خالو طارق", "بو بدر", "بدر", "دلال", "عزوز", "ميرة", "بو راشد", "راشد", "حمودي", "تيتة سعاد", "مروة", "شريف", "عمو حسني", "كريم", "هالة", "مريم"];
let n = 0;
const row = (to: string, question: string, answer?: string): AskRow => ({
  id: `r${++n}`, status: answer ? "done" : "delivered", from_user_id: "asker", to_user_id: to, family_id: "f",
  created_at: "2026-12-27T08:00:00Z", payload: { question, answer, free: true, notes: [] },
}) as AskRow;
const tell = (who: string, said: string, rows: AskRow[]) => {
  const hit = reportsOn(said, { by: who, name: who, at: `t${++n}` }, rows, N);
  for (const h of hit) h.row.payload.notes!.push(h.note);
  return hit;
};
const sum = (rows: AskRow[]) => {
  const s = standing(rows, N);
  return {
    did: s.did.map((d) => `${d.name}: ${d.text}`), left: s.left.map((l) => `${l.state}: ${l.part}`), open: s.open.map((o) => o.text),
    next: s.next.map((o) => o.text), paid: s.paid.reduce((a, p) => a + p.amount, 0),
  };
};

Deno.test("p1: somebody else takes her, the scan is done and the stove is left", () => {
  const m = row("مروة", "تقدري تودي تيتة الأشعة الساعة ١٢ عشان مينفعش تتأجل؟", "ماشي انا فاضية");
  const sh = row("شريف", "تقدر تستقبل فني البوتاجاز الساعة ٤ ونص؟", "لا، بعد ٤ ونص");
  tell("مروة", "الحقوني العربية عطلت مني عند كوبري عباس ومش هقدر اروح مع تيتة المعمل خلاص", [m, sh]);
  assertEquals(sum([m]).left, ["no: تودي تيتة الأشعة الساعة ١٢"]);
  const h = row("عمو حسني", "تقدر تنزل تودي تيتة بسرعة قبل ١٢؟", "تمام انا تحت البيت بعد ١٠ دقايق وهاخد تيتة");
  const sh2 = row("شريف", "تقدر تحضر البوتاجاز الساعة ٤:٤٥؟", "تمام ٤:٤٥ هكون واصل البيت");
  assertEquals(sum([m, sh, h, sh2]).left, ["yes: تنزل تودي تيتة بسرعة قبل ١٢", "yes: تحضر البوتاجاز الساعة ٤:٤٥"]);
  tell("عمو حسني", "الحمد لله تيتة خلصت الأشعة وراجع بيها ودفعت ٩٠٠ جنيه من الفلوس اللي خدتها", [m, sh, h, sh2]);
  const s = sum([m, sh, h, sh2]);
  assertEquals(s.left, ["yes: تحضر البوتاجاز الساعة ٤:٤٥"]);
  assertEquals(s.paid, 900);
  assert(s.did[0].includes("تيتة خلصت الأشعة"), s.did[0]);
});

Deno.test("p2: clothes stay open until somebody else gets them, freon is left", () => {
  const f = row("فهد", "تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟"), a = row("أبو فهد", "تقدر تكلم فني مكيف المجلس؟");
  tell("فهد", "ابشري شريت التمر والحلا ودفعت ٣٦٠ ريال بس يوم مريت الخياط كان مقفل للصلاة ما استلمت الثياب", [f, a]);
  let s = sum([f, a]);
  assertEquals(s.did, ["فهد: شريت التمر والحلا"]);
  assertEquals(s.left, ["wait: تمر الخياط تاخذ الثياب", "wait: تكلم فني مكيف المجلس"]);
  assert(s.open[0].includes("مقفل"));
  assertEquals(s.paid, 360);
  tell("نورة", "توني اتذكرت اقول لكم انا مريت الخياط الصبح بدري قبل الصلاة واستلمت الثياب كلها ودفعت ٢٤٠ ريال وحطيتها بدولاب المجلس", [f, a]);
  s = sum([f, a]);
  assertEquals(s.left, ["wait: تكلم فني مكيف المجلس"]);
  assertEquals(s.open, []);
  assertEquals(s.paid, 600);
  tell("أبو فهد", "كلمت الفني وجاي المجلس الساعة وحدة الظهر يشيك على المكيف", [f, a]);
  s = sum([f, a]);
  assertEquals(s.left, []);
  assert(s.next[0].includes("الساعة وحدة"));
  tell("أبو فهد", "الفني جا ونظف الفلاتر وخذ ١٥٠ ريال بس قال الفريون ناقص وما معاه اسطوانة اليوم فبيجي بكرة الجمعة يعبي فريون", [f, a]);
  s = sum([f, a]);
  assert(s.did.some((d) => d.includes("ونظف الفلاتر")), s.did.join("|"));
  assert(s.open.join().includes("الفريون ناقص"), s.open.join());
  assert(s.next.join().includes("بكرة"), s.next.join());
  assertEquals(s.paid, 750);
});

Deno.test("p3: paying the insurance does not hand in the papers", () => {
  const bu = row("بو راشد", "تقدر تودي ميرة تسلم أوراق السكن وتجيب حمودي من المدرسة ١:٤٥؟");
  const me = row("ميرة", "تقدرين تسلمين أوراق السكن قبل ٤؟");
  tell("ميرة", "انا حولت ١٠٠٠ درهم تامين السكن اونلاين الحينه بس باقي اسلم الورق الاصلي باليد قبل الساعة ٤ العصر", [bu, me]);
  let s = sum([me]);
  assertEquals(s.left, ["wait: تسلمين أوراق السكن قبل ٤"]);
  assertEquals(s.paid, 1000);
  assert(s.did[0].includes("تامين السكن") && s.open[0].includes("باقي اسلم"));
  tell("بو راشد", "خلاص انا دبرت نفسي وحجزت تاكسي للمطار ودفعت ١٣٠ درهم اونلاين والحينه ميرة تروم تاخذ سيارتي تخلص اوراق السكن وتمر على حمودي ١:٤٥", [bu, me]);
  s = sum([bu, me]);
  assert(s.left.length >= 3, s.left.join("|"));
  tell("بو راشد", "خبر طارئ شركة الطيران قدمت رحلتي من ٩ المسا لين ٤ العصر يعني ما بروم اروح ويا ميرة ولا اجيب حمودي", [bu]);
  assertEquals(sum([bu]).left.filter((l) => l.startsWith("no:")).length, sum([bu]).left.length);
});

Deno.test("p4: the insulin is bought by somebody nobody asked", () => {
  const b = row("بدر", "اليوم لازم نخلص شغلتين: إبر أنسولين بو بدر قبل الغدا الساعة ١ ودفتر السيارة اللي يخلص اليوم، تقدر تخلصهم؟", "انشالله يمه الحين بروح الفحص الفني والدفتر وبعدها بمر المستوصف اييب إبر يبا");
  tell("بدر", "خلصت الفحص الفني وجددت الدفتر ودفعت ٣٥ دينار بس الشارع واقف زحمة حيل وما يمديني اوصل المستوصف قبل لا يصكرونه", [b]);
  let s = sum([b]);
  assertEquals(s.left, ["no: إبر أنسولين بو بدر قبل الغدا الساعة ١"]);
  assertEquals(s.open, []);
  assertEquals(s.paid, 35);
  const d = row("دلال", "تقدرين الحين تروحين الصيدلية الخاصة تشترين إبر الأنسولين بسرعة قبل الساعة ١؟", "تمام طالعة الحين بعد خمس دقايق بروح الصيدلية الخاصة اشتريهم");
  tell("عزوز", "لحظة يا جماعة توني اتذكرت اقول لكم انا شريت علبة إبر أنسولين احتياط امس ب ٢٨ دينار وحطيتها بحافظة الدوا مالت يبا ونسيت اعلمكم", [b, d]);
  s = sum([b, d]);
  assertEquals(s.left, []);
  assertEquals(s.paid, 63);
  assert(!s.did.join().includes("نسيت"));
});

Deno.test("p5: books, check and fee are done; the loan stays hidden and the screen open", () => {
  const t = row("خالو طارق", "تقدر تجيب كتب يوسف وتودي لاب توب سلمى للمحل؟"), y = row("أبو يوسف", "تقدر تروح البنك تدفع قسط مدرسة يوسف ١٥٠٠ جنيه؟");
  tell("خالو طارق", "انا جبت كتب يوسف ب ٣٨٠ جنيه وعملت كشف على اللاب ب ١٠٠ جنيه بس طلع قطعة الشاشة مش موجودة ومش هتوصل قبل يوم التلات", [t, y]);
  let s = sum([t, y]);
  assertEquals(s.paid, 480);
  assert(s.open[0].includes("مش موجودة"), s.open.join());
  const t2 = row("خالو طارق", "تقدر تسلف سلمى لابه النهارده قبل ٦ ولو فاضي تروح البنك بدل أبو يوسف عشان أبو يوسف تعبان؟", "هسلفها اللاب بتاعي الساعة ٤ ونص بس مقدرش أروح البنك خالص");
  tell("أبو يوسف", "خلاص مدام طارق مش فاضي انا دفعت قسط مدرسة يوسف ١٥٠٠ جنيه أونلاين من التطبيق وخلصنا", [t, y, t2]);
  s = sum([t, y, t2]);
  assertEquals(s.paid, 1980);
  assertEquals(s.left, ["wait: تسلف سلمى لابه النهارده قبل ٦"]);
  assert(!JSON.stringify(s).includes("تعبان"));
});

Deno.test("the same thing asked of two people is done once", () => {
  const a = row("كريم", "تقدر تجيب عيش؟"), b = row("هالة", "تقدري تجيبي عيش؟", "مش هقدر");
  tell("كريم", "جبت العيش", [a]);
  assertEquals(sum([a, b]).left, []);
});

Deno.test("everyday sentences report nothing", () => {
  const rows = [row("كريم", "تقدر تجيب عيش ولبن؟"), row("هالة", "تقدري تودي تيتة الدكتور بكرة؟"), row("كريم", "تقدر تستنى الفني يوم الاتنين؟")];
  const all = [
    "جبت هدية لماما", "خلصت الواجب", "دفعت الكهربا ٣٠٠ جنيه", "كلمت ماما النهارده", "صرفت ٥٠ على القهوة", "الدكتور قال ارتاح", "اشتريت لبس جديد",
    "تيتة تعبانة", "هجيب عيش وانا جاي", "وصلت الشغل", "الفني سعره غالي", "رحت الدكتور", "بروح اجيب اللبن", "ياريت حد يجيب عيش", "جبت العيش؟",
    "ما جبت العيش", "لو جبت العيش كلمني", "جارتنا جابت عيش", "قالت انها جابت العيش", "نفسي اجيب عيش", "عايز عيش ولبن", "دفعت ٥٠ جنيه",
  ];
  for (const s of all) for (const who of ["مريم", "هالة"]) assertEquals(tell(who, s, rows), [], `${who}: ${s}`);
});

Deno.test("a private reason is in no note", () => {
  const rows = () => [row("كريم", "تقدر تجيب عيش ولبن؟")];
  for (const s of ["جبت اللبن بس العيش لا عشان تعبان", "جبت اللبن وما قدرت اجيب العيش عندي مشوار", "جبت اللبن بس المحل مقفل وانا تعبان", "جبت اللبن وانا مشغول"]) {
    assert(!/تعبان|مشوار|مشغول/.test(JSON.stringify(tell("كريم", s, rows()).map((h) => h.note))), s);
  }
  assertEquals(tell("كريم", "جبت اللبن بس لا تقول لحد", rows()), []);
});

Deno.test("one item missed stays, and both kinds of digits are money", () => {
  const r = row("كريم", "تقدر تجيب عيش ولبن؟");
  tell("كريم", "جبت اللبن بس نسيت العيش", [r]);
  const s = sum([r]);
  assertEquals(s.left, ["wait: تجيب عيش"]);
  assertEquals(s.open, []);
  for (const said of ["جبت اللبن ودفعت ٣٠ جنيه", "جبت اللبن ودفعت 30 جنيه"]) assertEquals(workSaid(said).reduce((a, x) => a + x.paid, 0), 30);
  assertEquals(partsOf("تقدر تجيب عيش ولبن؟", N).length, 2);
});

Deno.test("what is asked of her is a verb too, and a thing that sounds like one is not", () => {
  const verbs = (q: string) => partsOf(q, ["ماما"]).flatMap((p) => p.verbs);
  assertEquals(verbs("تقدري تجيبي العيش النهارده؟"), ["جيب"]);
  assertEquals(verbs("تقدرين تجيبين الخبز؟"), ["جيب"]);
  assertEquals(verbs("تقدرين تودين ماما المستشفى؟"), ["ودي"]);
  assertEquals(verbs("تقدري تشتري الدوا وتوصلي ماما؟"), ["شتري", "وصل"]);
  for (const q of ["تمرين يوسف الساعة كام؟", "تليفون ماما فين؟", "التعيين أخباره إيه؟", "تدريبي الساعة كام؟"]) assertEquals(verbs(q), [], q);
});

Deno.test("short imperatives split, keep root و, and track goes", () => {
  const parts = partsOf("هاتي العيش وجيبي اللبن ووصلي ماما للدكتور", ["ماما"]);
  assertEquals(parts.map((p) => p.text), ["هاتي العيش", "جيبي اللبن", "وصلي ماما للدكتور"]);
  assertEquals(parts.map((p) => p.things), [["العيش"], ["اللبن"], ["للدكتور"]]);
  assertEquals(parts.map((p) => p.who), [[], [], ["ماما"]]);
  assertEquals(parts.map((p) => p.verbs), [["جيب"], ["جيب"], ["وصل"]]);
  assertEquals(parts.map((p) => p.goes), [false, false, true]);

  // Leading root «و» stays on وصلي / وصل / ودي; conjunction «و» is still stripped on وجيبي.
  assertEquals(partsOf("وصلي ماما للدكتور", ["ماما"])[0].text, "وصلي ماما للدكتور");
  assertEquals(partsOf("وصّلي ماما للدكتور", ["ماما"])[0].text, "وصّلي ماما للدكتور");
  assertEquals(partsOf("وصل ماما للدكتور", ["ماما"])[0].text, "وصل ماما للدكتور");
  assertEquals(partsOf("ودي ماما للدكتور", ["ماما"])[0].text, "ودي ماما للدكتور");
  assertEquals(partsOf("وديها للدكتور", ["ماما"])[0].text, "وديها للدكتور");
  assertEquals(partsOf("هات العيش وجيبي اللبن", ["ماما"]).map((p) => p.text), ["هات العيش", "جيبي اللبن"]);

  // Other short imperatives are read as verbs too.
  const verbs = (q: string) => partsOf(q, ["ماما"]).flatMap((p) => p.verbs);
  assertEquals(verbs("هات العيش"), ["جيب"]);
  assertEquals(verbs("جيب اللبن"), ["جيب"]);
  assertEquals(verbs("وصل ماما للدكتور"), ["وصل"]);
  assertEquals(verbs("ودي ماما للدكتور"), ["ودي"]);
  assertEquals(verbs("خدي الدوا"), ["اخد"]);
  assertEquals(verbs("خذي الدوا"), ["اخذ"]);
  assertEquals(verbs("اشتري الدوا"), ["شتري"]);
  assertEquals(verbs("خدي تليفوني"), ["اخد"]);

  // Reporting back closes the parts including the goes-part.
  const r = row("هالة", "هاتي العيش وجيبي اللبن ووصلي ماما للدكتور");
  tell("هالة", "جبت العيش واللبن", [r]);
  assertEquals(sum([r]).left, ["wait: وصلي ماما للدكتور"]);
  tell("هالة", "وصلت ماما للدكتور", [r]);
  assertEquals(sum([r]).left, []);
});

Deno.test("ambiguous everyday sentences are not read as imperative orders", () => {
  const names = ["ماما", "فرحات", "نورهات"];
  const mustNot = [
    "وصلي العصر",
    "صلي على النبي",
    "وصلي على النبي",
    "وصل الطرد",
    "ماما وصلت",
    "جيبي فاضي",
    "في جيبي ٥٠ جنيه",
    "فرحات جاي بكرة",
    "نورهات وصلت",
    "هاتف ماما مقفول",
    "ودي أنام",
    "ودي أرتاح شوية",
    "ودي أشتري لبس",
    "خدي بيوجعني",
    "خدي وارم",
    "في خدي حبوب",
    "كريم اشترى العيش",
    "كريم ودى ماما للدكتور",
    "وصلني الخبر",
  ];
  for (const q of mustNot) {
    assertEquals(partsOf(q, names).flatMap((p) => p.verbs), [], q);
  }
  assertEquals(partsOf("وصل الطرد", names)[0].text, "وصل الطرد");
  assertEquals(partsOf("ماما وصلت", names).map((p) => p.text), ["ماما وصلت"]);
});

Deno.test("payment verbs, active participles, Gulf not-yet, and moved visits", () => {
  // Fix 1: حاسبت / حاسبنا and active participles (أنا دافع / أنا شاري) count money and close the job.
  const sa = row("سعود", "تقدر تشتري القهوة والهيل وتمر المغسلة تاخذ الثياب؟", "تمام");
  tell("سعود", "شريت القهوة والهيل وحاسبت 195 ريال بس المغسلة مقفلة وما أخذت الثياب", [sa]);
  assertEquals(sum([sa]).paid, 195);
  assertEquals(sum([sa]).left, ["yes: تمر المغسلة تاخذ الثياب"]);

  const eg = row("مازن", "تقدر تجيب التمر واللبن وتمر المخبز؟", "تمام");
  tell("مازن", "جبت التمر واللبن وحاسبنا 210 جنيه بس المخبز قافل", [eg]);
  assertEquals(sum([eg]).paid, 210);
  assertEquals(sum([eg]).left, ["yes: تمر المخبز"]);

  const kw = row("بو جاسم", "تقدر تدفع اشتراك النادي؟");
  tell("خالي مشعل", "أنا دافع اشتراك النادي بنفسي أمس 55 دينار", [kw]);
  assertEquals(sum([kw]).left, []);
  assertEquals(sum([kw]).paid, 55);

  const med = row("سعود", "تقدر تجيب الدوا؟");
  tell("عمي تركي", "أنا شاري الدوا بنفسي أمس 85 ريال", [med]);
  assertEquals(sum([med]).left, []);
  assertEquals(sum([med]).paid, 85);

  // Fix 3: «ما بعد جهزت» / «للحين ما وصل» keep undone items open; moved doctor visit is never closed as done.
  const sa2 = row("سعود", "تقدر تشتري القهوة والهيل وتمر المغسلة تاخذ الثياب؟", "تمام");
  tell("سعود", "شريت القهوة والهيل ب 195 ريال بس الثياب ما بعد جهزت", [sa2]);
  assertEquals(sum([sa2]).paid, 195);
  assertEquals(sum([sa2]).left, ["yes: تمر المغسلة تاخذ الثياب"]);

  const kw2 = row("جاسم", "تقدر تييب الحليب والخبز وتمر الصيدلية تاخذ الدوا؟", "تمام");
  tell("جاسم", "يبت الحليب والخبز ودفعت 14 دينار بس الدوا للحين ما وصل", [kw2]);
  assertEquals(sum([kw2]).paid, 14);
  assertEquals(sum([kw2]).left, ["yes: تمر الصيدلية تاخذ الدوا"]);

  const visit = row("رنا", "تقدري تودي تيتة نادية كشف العيون الساعة 5؟", "تمام");
  assertEquals(tell("رنا", "كشف تيتة نادية اتنقل للساعة 7 بالليل وفي فرع المعادي بدل مدينة نصر", [visit]), []);
  assertEquals(tell("رنا", "موعد تحليل تيتة نادية تغير صار بكرة الصبح بفرع الروضة", [visit]), []);
  assertEquals(sum([visit]).left, ["yes: تودي تيتة نادية كشف العيون الساعة 5"]);

  // Still to come: the medicine stays open and no money is counted.
  for (const s of ["أنا شاري الدوا بكرة 85 ريال", "أنا جايب الدوا وأنا راجع", "خلاص أنا شاري الدوا العصر"]) {
    const later = row("سعود", "تقدر تجيب الدوا؟", "تمام");
    tell("سعود", s, [later]);
    assertEquals(sum([later]).left, ["yes: تجيب الدوا"], s);
    assertEquals(sum([later]).paid, 0, s);
  }
  // «اتغير» and «اتحول» of a thing are not a visit that moved.
  assert(workSaid("اللمبة اتغيرت").every((x) => !x.blocked));
  assertEquals(workSaid("دفعت الفاتورة واتحولت الفلوس").map((x) => x.kind), ["did"]);

  // Everyday sentences that must NOT trigger reports.
  const open = [row("سعود", "تقدر تدفع اشتراك النادي؟"), row("رنا", "تقدري تودي تيتة نادية كشف العيون الساعة 5؟")];
  for (const s of ["دافع عن حقه قدام الكل", "حاسب يا واد لا تقع", "للحين ما قررت أطلع", "كشف الحساب اتغير الشهر ده"]) {
    assertEquals(tell("سعود", s, open), [], s);
  }
});

Deno.test("takesOver reads Egyptian, Saudi, Emirati and Kuwaiti takeovers and resolves the right parts", () => {
  const names = ["منى", "وليد", "سما", "طلال", "عنود", "خالتي هدى"];
  const mk = (to: string, q: string, answer?: string): AskRow => ({
    ...row(to, q, answer), from_user_id: "منى", payload: { question: q, answer, free: true, from_alias: "منى", to_alias: to, notes: [] },
  });
  const oneNo = [mk("وليد", "تقدر تجيب النظارة من المحل؟", "مش هقدر")];
  const takeovers = [
    // Egyptian
    "خلاص أنا هجيبه بدل وليد",
    "أنا اللي هجيب النظارة",
    "ولا يهمك أنا هاخدها",
    "خليها عليا",
    "سيبوها عليا",
    "عليا أنا",
    // Saudi
    "ما عليكم أنا بمر عليه بدال وليد",
    "خلوها علي أنا",
    "أوديها عنه",
    "آخذها مكانه",
    // Emirati
    "باخذها بداله",
    "خلاص بروح أنا مكانه",
    "بجيبه عن وليد",
    // Kuwaiti
    "ما عليكم أنا بييبها بداله",
    "خلوها علي",
  ];
  for (const s of takeovers) {
    assert(mayTakeOver(s), `mayTakeOver: ${s}`);
    assertEquals(takesOver(s, "سما", oneNo, names).map((h) => [h.row.id, h.parts]), [[oneNo[0].id, [0]]], s);
  }

  // Naming a thing or person picks only that part; naming only who is replaced picks their open parts.
  const a = mk("طلال", "تقدر تجيب البطارية وتوصل خالتي هدى العيادة؟", "تمام");
  const b = mk("عنود", "تقدرين تستلمين الطرد من البريد؟", "ما أقدر");
  assertEquals(takesOver("خلاص أنا هجيب البطارية بدل طلال", "سما", [a, b], names), [{ row: a, parts: [0] }]);
  assertEquals(takesOver("خلي خالتي هدى عليا", "سما", [a, b], names), [{ row: a, parts: [1] }]);
  assertEquals(takesOver("ما عليكم أنا بروح بدال طلال", "سما", [a, b], names), [{ row: a, parts: [0, 1] }]);
  // Nothing named: picks the single "no" part even when another row is open.
  assertEquals(takesOver("خليها عليا", "سما", [a, b], names), [{ row: b, parts: [0] }]);
  // Two "no" parts or two open parts with nothing named: never guess.
  const c = mk("وليد", "تقدر تشتري تذاكر القطر؟", "لا صعب");
  assertEquals(takesOver("خليها عليا", "سما", [b, c], names), []);
  const d = mk("طلال", "تقدر تجيب البطارية؟"), e = mk("عنود", "تقدرين تستلمين الطرد؟");
  assertEquals(takesOver("خليها عليا", "سما", [d, e], names), []);
  // Speaker's own addressed row is never taken over.
  assertEquals(takesOver("خلاص أنا هجيبه بداله", "وليد", oneNo, names), []);
});

Deno.test("everyday sentences are never read as takeovers", () => {
  const names = ["منى", "وليد", "سما", "طلال", "عنود"];
  const mk = (to: string, q: string, answer?: string): AskRow => ({
    ...row(to, q, answer), from_user_id: "منى", payload: { question: q, answer, free: true, from_alias: "منى", to_alias: to, notes: [] },
  });
  const open = [mk("وليد", "تقدر تجيب المفاتيح من الورشة؟", "مش هقدر")];
  const notTakeovers = [
    "هاخدها بدالك؟",
    "خليها عليا؟",
    "لو تعبان آخدها بدالك",
    "لو مش فاضي، خلاص أنا هجيبه بدالك",
    "تحب آخدها بدالك",
    "تبيني أوديها عنه",
    "ممكن أجيبه بدالك",
    "مش هقدر آخدها بدالك",
    "ما أقدر أوديها عنه",
    "ما راح أروح مكانه",
    "كنت هاخدها بدالك",
    "وليد هياخدها بدالي",
    "حد ياخدها بدالي",
    "هاخد شاي بدل القهوة",
    "هجيب الأخضر بدل الأصفر",
    "هاجي التلات بدل الاتنين",
    "وليد قال خلاص أنا آخدها",
    "عنود قالت خليها عليا",
    "الفاتورة عليا",
    "العشا عليا",
    "الغدا عليا النهارده",
    "عليا امتحان بكرة",
    "خليها على الله",
    "خليها على طلال",
    "دق علي لما توصل",
    "أنا هجيب المفاتيح وأنا راجع",
    "هاخد شاي بداله",
    "خلاص أنا هجيبه بداله بس لا تقول لحد",
  ];
  for (const s of notTakeovers) {
    assertEquals(takesOver(s, "سما", open, names), [], s);
  }
});

Deno.test("a complaint, a comfort or her own dose never moves a job off its person", () => {
  const names = ["منى", "وليد", "سما", "طلال"];
  const mk = (to: string, q: string, answer?: string): AskRow => ({
    ...row(to, q, answer), from_user_id: "منى", payload: { question: q, answer, free: true, from_alias: "منى", to_alias: to, notes: [] },
  });
  const pills = mk("وليد", "تقدر تجيب دوا الضغط من الصيدلية؟", "مش هقدر"), kids = mk("طلال", "تقدر تجيب العيال من المدرسة؟", "تمام");
  const take = (s: string) => takesOver(s, "سما", [pills, kids], names).map((h) => h.row);
  for (const s of [
    "الدوا غالي عليا", "الدوا تقيل عليا", "الدوا ده خطر عليا", "المدرسة بعيدة عليا", "العيال زعلانين عليا", "العيال كبروا عليا",
    "ولا يهمك أنا هكلمك بكرة", "خلاص أنا هنام", "خلاص أنا هاخد الدوا", "ولا يهمك أنا هاخد الدوا بعد الأكل", "أنا هاخد دوا الضغط بدل القرص التاني",
    "أنا هقعد مكان طلال في العربية", "صعب عليا أجيب الدوا",
  ]) assertEquals(take(s), [], s);
  for (const s of ["متشيلوش هم الدوا عليا", "خلاص يا جماعة أنا هجيب الدوا", "هاخد الدوا أنا بدل وليد", "سيب الدوا عليا يا وليد", "خلاص دوا الضغط علي"]) assertEquals(take(s), [pills], s);
  for (const s of ["العيال عليا النهارده", "أنا هجيب العيال بدل طلال"]) assertEquals(take(s), [kids], s);
});

Deno.test("Gulf women's «إني» works as I in a takeover, never as 'that I', and jokes/quotes/past/medicine stay off", () => {
  const names = ["منى", "وليد", "سما", "طلال", "عنود"];
  const mk = (to: string, q: string, answer?: string): AskRow => ({
    ...row(to, q, answer), from_user_id: "منى", payload: { question: q, answer, free: true, from_alias: "منى", to_alias: to, notes: [] },
  });
  const open = [mk("وليد", "تقدر تجيب العيش من المخبز؟", "مش هقدر")];
  const positives = [
    "خلاص إني أسويها عنك",
    "خلاص إني أسويها",
    "ولا يهمك إني أجيبها",
    "إني اللي بسويها",
    "إني اللي بجيب العيش",
    "خليها علي إني",
    "أبشري إني أسويها",
    "خلاص العيش إني أجيبه عنك",
    "ما عليك إني بمر عليه بدال وليد",
  ];
  for (const s of positives) {
    assert(mayTakeOver(s), `mayTakeOver: ${s}`);
    assertEquals(takesOver(s, "سما", open, names).map((h) => [h.row.id, h.parts]), [[open[0].id, [0]]], s);
  }

  const negatives = [
    // «إني» meaning "that I"
    "قلتلك إني هاخدها بكرة",
    "قلتلك إني هاخدها بدالك",
    "قلت له إني أسويها عنك",
    "أعرف إني بسويها عنك",
    "أدري إني بسويها بدالك",
    "خبرتك إني بروح بداله",
    "حسيت إني بسويها عنك",
    "تذكرت إني بجيبها عنك",
    "مع إني بسويها عنك",
    "رغم إني هجيبها بدالك",
    "المشكلة إني بسويها بداله",
    "وعدتك إني أجيبها عنك",
    "على إني أسويها عنك",
    "ترا إني هاخدها بدالك",
    // Questions
    "إني أسويها عنك؟",
    "تبيني إني أسويها عنك",
    // Refusals
    "ما أقدر إني أسويها عنك",
    "مش هقدر أسويها عنك",
    // Somebody quoted
    "عنود قالت خلاص إني أسويها عنك",
    "وليد قال: إني بسويها بدالك",
    "قلتلك، إني هاخدها بدالك",
    // Past tense
    "كنت إني أسويها عنك",
    "أمس إني سويتها عنك",
    // Jokes
    "أمزح خلاص إني أسويها عنك",
    "بهزر خليها عليا",
    "خلاص أنا هجيبها بدالك، بهزر",
    "أتغشمر خلوها علي",
    "ههه خليها عليا أمزح",
  ];
  for (const s of negatives) {
    assertEquals(takesOver(s, "سما", open, names), [], s);
  }

  // Medicine keeps its rule under «إني» too.
  const med = [mk("وليد", "تقدر تجيب دوا الضغط من الصيدلية؟", "مش هقدر")];
  for (const s of ["خلاص إني آخذ الدوا", "ولا يهمك إني هاخد الدوا بعد الأكل"]) {
    assertEquals(takesOver(s, "سما", med, names), [], s);
  }
});

Deno.test("B.1: لسا/لسه splits only after a predicate, keeping coordinated subjects together", () => {
  const g = workSaid("بس اللحم والخضار لسا باخذها بكرة الصبح قبل لا نمشي");
  assertEquals(g.length, 1);
  assertEquals(g[0].kind, "next");
  assert(g[0].text.includes("اللحم والخضار"), g[0].text);

  // Predicate before و + subject + لسا still splits.
  const s = workSaid("وما قلت لكم والعزبة لسا يبي لها ترتيب بكرة");
  assert(s.length >= 2 && s.some((p) => p.text.includes("العزبة لسا")), JSON.stringify(s));

  // Egyptian equivalent keeps both items together.
  const eg = workSaid("بس العيش والجبنة لسه هجيبها بكرة الصبح");
  assertEquals(eg.length, 1);
  assertEquals(eg[0].kind, "next");
  assert(eg[0].text.includes("العيش والجبنة"), eg[0].text);
});

Deno.test("B.2: spentOn strips يا ام X, تراي, and time phrases, but keeps من + place", async () => {
  const { spentOn } = await import("./familyWork.ts");
  assertEquals(spentOn("ابشري يا ام فيصل توي جبت الموية والخبز والتمر"), "الموية والخبز والتمر");
  assertEquals(spentOn("تراي شاري الحطب من يوم الثلاثاء ب ١٨٠ ريال"), "الحطب");
  assertEquals(spentOn("حاضر يا ام كريم لسه جبت العيش والجبنة من يوم الأحد ب ٦٠ جنيه"), "العيش والجبنة");
  // Negative: من before a place stays.
  assertEquals(spentOn("جبت الدوا من الصيدلية ب ٨٠ جنيه"), "الدوا من الصيدلية");
});

Deno.test("B.3: planned-only row gets only next, marks part as yes (not done), and ignores unrelated rows", () => {
  const r1 = row("فيصل", "تقدر ترتب العزبة وتعبي دبة الغاز؟");
  const r2 = row("فيصل", "تقدر تجيب شاي وقهوة معك؟");
  const r3 = row("فيصل", "تقدر تجيب الفحم معك؟");
  const hits = tell(
    "فيصل",
    "ابشري يا يمة توي رتبت العزبة وعبيت دبة الغاز ودفعت ٩٠ ريال بس الشاي والقهوة باخذها بكرة الصبح قبل الطلعة",
    [r1, r2, r3],
  );
  assertEquals(hits.length, 2);
  const h1 = hits.find((h) => h.row.id === r1.id)!;
  const h2 = hits.find((h) => h.row.id === r2.id)!;
  assertEquals(h1.note.paid, 90);
  assertEquals(h1.note.next, undefined);
  assertEquals(h2.note.did, undefined);
  assertEquals(h2.note.paid, undefined);
  assertEquals(h2.note.open, undefined);
  assert(h2.note.next?.includes("الشاي والقهوة"), JSON.stringify(h2.note));
  assertEquals(sum([r2]).left, ["yes: تجيب شاي", "yes: قهوة معك"]);
  assertEquals(sum([r3]).left, ["wait: تجيب الفحم معك"]);

  // Egyptian variant
  const e1 = row("كريم", "تقدر تجيب العيش؟");
  const e2 = row("كريم", "تقدر تجيب اللبن والبيض؟");
  const eHits = tell("كريم", "حاضر جبت العيش ودفعت ٣٠ جنيه بس اللبن والبيض هجيبهم بكرة الصبح", [e1, e2]);
  assertEquals(eHits.length, 2);
  assertEquals(eHits.find((h) => h.row.id === e2.id)!.note.did, undefined);
  assertEquals(sum([e2]).left, ["yes: تجيب اللبن", "yes: البيض"]);
});

Deno.test("p8 point 5: saying they will do that very thing ends the old trouble, and only theirs about it", () => {
  const stuck = { by: "u2", name: "يوسف", at: "2026-12-31T12:00:00Z", open: "السوبرماركت كان قافل، فلسه ماجبتش اللبن والعيش" };
  const after = (by: string, name: string, next: string) =>
    standing({
      id: "r", from_user_id: "u1", to_user_id: "u2", payload: { question: "تقدر تجيب لبن وعيش؟", notes: [stuck, { by, name, at: "2026-12-31T13:00:00Z", next }] },
    } as never).open.length;
  assertEquals(after("u2", "يوسف", "هعدي النهاردة بالليل أجيب اللبن والعيش"), 0);
  assertEquals(after("u2", "يوسف", "بكرة الصبح هشتري العيش"), 0);
  assertEquals(after("u2", "يوسف", "بالليل هجيب الدوا"), 1);
  assertEquals(after("u3", "خالد", "بالليل هجيب العيش"), 1);
});
