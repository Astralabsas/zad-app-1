// What is sent to a relative in the customer's name. The first list is the five problems of an outside examiner; the last lists are
// everyday sentences that must send nothing.
import { assert, assertEquals } from "jsr:@std/assert";
import { groupOf } from "./execFamilyRelay.ts";
import { mayOrder, readOrders } from "./familyOrders.ts";
import { type Book, nameBook } from "./familyQuestion.ts";

const book = (...people: Array<[string, string]>): Book =>
  nameBook(people.map(([name, label]) => ({ userId: name, alias: name, label, aliases: [] })) as unknown as Parameters<typeof nameBook>[0], [], "mother");
const SCAN = book(["تيتة سعاد", "جدة"], ["شريف", "ابن"], ["مروة", "بنت"], ["عمو حسني", "عم"]);
const GUESTS = book(["أبو فهد", "زوج"], ["فهد", "ابن"], ["نورة", "بنت"], ["سلمان", "ابن"]);
const FLIGHT = book(["بو راشد", "زوج"], ["راشد", "ابن"], ["ميرة", "بنت"], ["حمودي", "ابن"]);
const INSULIN = book(["بو بدر", "زوج"], ["بدر", "ابن"], ["دلال", "بنت"], ["عزوز", "ابن"]);
const SCHOOL = book(["أبو يوسف", "زوج"], ["سلمى", "بنت"], ["خالو طارق", "أخ"], ["يوسف", "ابن"]);
const HOME = book(["كريم", "ابن"], ["هالة", "بنت"], ["جوزي", "زوج"], ["تيتة", "جدة"]);

const read = (said: string, home: Book, gulf = false) => {
  const r = mayOrder(said) ? readOrders(said, home, groupOf, gulf) : null;
  return r && { whole: r.whole, orders: r.orders.map((o) => `${o.group ?? o.to.map((p) => p.name).join("+")}: ${o.text}`) };
};
const reads = (said: string, home: Book, orders: string[], gulf = false, whole = true) => assertEquals(read(said, home, gulf), { whole, orders }, said);

Deno.test("the examiner's five families: each person reads their own part, in their own words", () => {
  reads("معايا ٢٢٠٠ جنيه ف الدرج واسالي مروة تودي تيتة الأشعة الساعة ١٢ عشان مينفعش تتأجل وشوفي شريف يستقبل فني البوتاجاز الساعة ٤ ونص", SCAN, [
    "مروة: تقدري تودي تيتة الأشعة الساعة ١٢ عشان مينفعش تتأجل؟", "شريف: تقدر تستقبل فني البوتاجاز الساعة ٤ ونص؟",
  ]);
  reads("طب شوف عمو حسني يمكن ينزل يودي تيتة بسرعة قبل ١٢ وقول لشريف يشوف لو يقدر يحضر البوتاجاز الساعة ٤:٤٥", SCAN, [
    "عمو حسني: تقدر تنزل تودي تيتة بسرعة قبل ١٢؟", "شريف: تقدر تحضر البوتاجاز الساعة ٤:٤٥؟",
  ]);
  reads("معنا ١٨٠٠ ريال للعزيمة الحين اسال فهد يجيب التمر والحلا ويمر الخياط ياخذ الثياب وشوف ابو فهد يكلم فني مكيف المجلس", GUESTS, [
    "فهد: تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟", "ابو فهد: تقدر تكلم فني مكيف المجلس؟",
  ], true);
  reads("انزين اسال راشد لو يقدر ياخذ حمودي ١:٤٥ ويودي ميرة تسلم اوراق السكن قبل ٤", FLIGHT, ["راشد: تقدر تاخذ حمودي ١:٤٥ وتودي ميرة تسلم اوراق السكن قبل ٤؟"], true);
  reads("عندنا ١٦٠ دينار واليوم لازم نخلص شغلتين: إبر أنسولين بو بدر قبل الغدا الساعة ١ ودفتر السيارة اللي يخلص اليوم اسال بدر يخلصهم", INSULIN, [
    "بدر: اليوم لازم نخلص شغلتين: إبر أنسولين بو بدر قبل الغدا الساعة ١ ودفتر السيارة اللي يخلص اليوم، تقدر تخلصهم؟",
  ], true);
  reads("دز حق دلال الحين تروح الصيدلية الخاصة تشتري إبر الأنسولين بسرعة قبل الساعة ١", INSULIN, [
    "دلال: تقدرين الحين تروحين الصيدلية الخاصة تشترين إبر الأنسولين بسرعة قبل الساعة ١؟",
  ], true);
  reads("معانا ٣٥٠٠ جنيه عايزين خالو طارق يجيب كتب يوسف ويودي لاب توب سلمى للمحل وأبو يوسف يروح البنك يدفع قسط مدرسة يوسف ١٥٠٠ جنيه", SCHOOL, [
    "خالو طارق: تقدر تجيب كتب يوسف وتودي لاب توب سلمى للمحل؟", "أبو يوسف: تقدر تروح البنك تدفع قسط مدرسة يوسف ١٥٠٠ جنيه؟",
  ]);
  reads("فكر خالو طارق يجيب الشاحن مع اللاب الساعة ٤ ونص عشان البطارية متخلصش في الامتحان", SCHOOL, [
    "خالو طارق: تقدر تجيب الشاحن مع اللاب الساعة ٤ ونص عشان البطارية متخلصش في الامتحان؟",
  ]);
});

Deno.test("what the relative does changes to «you»; what anybody else does stays", () => {
  reads("قولي لكريم يجيب عيش وهو جاي وابعتي لهالة تعمل الغدا", HOME, ["كريم: تقدر تجيب عيش وإنت جاي؟", "هالة: تقدري تعملي الغدا؟"]);
  reads("خلي كريم يكلم السباك ييجي ويصلح الحنفية ويشتري لمبة", HOME, ["كريم: تقدر تكلم السباك ييجي ويصلح الحنفية ويشتري لمبة؟"]);
  reads("اسأل كريم يودي هالة الدرس ويرجع ياخد تيتة", HOME, ["كريم: تقدر تودي هالة الدرس وترجع تاخد تيتة؟"]);
  reads("اسأل هالة تودي تيتة تعمل الأشعة وتجيب الدوا", HOME, ["هالة: تقدري تودي تيتة تعمل الأشعة وتجيب الدوا؟"]);
  reads("شوف كريم وهالة يروحوا يجيبوا تيتة", HOME, ["كريم+هالة: تقدروا تروحوا تجيبوا تيتة؟"]);
  reads("ابعت للعيال يجهزوا بدري وقول لكريم يجيب العربية", HOME, ["العيال: تقدروا تجهزوا بدري؟", "كريم: تقدر تجيب العربية؟"]);
  reads("الفني جاي الاتنين من ١٢ لـ٣، شوف هالة تستناه", HOME, ["هالة: الفني جاي الاتنين من ١٢ لـ٣، تقدري تستنيه؟"]);
});

Deno.test("an order to Zad after it is not sent to them, and then the model reads the message", () => {
  reads("اسأل هالة تقدر تستنى الفني وسجل ٥٠ جنيه قهوة", HOME, ["هالة: تقدري تستني الفني؟"], false, false);
  reads("قول لكريم يجيب عيش وضيفي لبن للقايمة", HOME, ["كريم: تقدر تجيب عيش؟"], false, false);
  reads("قول لكريم يجيب التمر وفكرني بكرة", HOME, ["كريم: تقدر تجيب التمر؟"], false, false);
  reads("قول لكريم يروح البنك واحسبلي فاضل كام", HOME, ["كريم: تقدر تروح البنك؟"], false, false);
  reads("قول لكريم يجيب عيش وشوف الميزانية", HOME, ["كريم: تقدر تجيب عيش؟"], false, false);
  // Nobody at home is called سمير: the model has to say so.
  reads("اسأل كريم يجيب عيش وقول لسمير يعمل الشاي", HOME, ["كريم: تقدر تجيب عيش؟"], false, false);
  reads("اسأل كريم يجيب الدوا. وسجل ١٠٠ جنيه بنزين", HOME, ["كريم: تقدر تجيب الدوا؟"], false, false);
  reads("صرفت ٥٠ على الخضار واسأل كريم يجيب العيال", HOME, ["كريم: تقدر تجيب العيال؟"], false, false);
});

Deno.test("everyday sentences send nothing", () => {
  for (
    const said of [
      "عايزة كريم يبطل سهر", "عايزة جوزي يكلمني كل يوم", "عايزة كريم يجيب عيش", "قالتلي اسأل كريم يجيب عيش", "مش عايزة أسأل كريم يجيب حاجة",
      "هالة وكريم رجعوا من المدرسة", "كريم هيجيب العيش وهالة هتعمل الغدا", "شوف كريم عمل ايه", "اسأل كريم فاضي بكرة؟", "كلم سمير يجيب العربية",
      "ماتقولش لكريم يجيب حاجة", "عايزة أروح لكريم وأجيب حاجات", "فكرني أكلم كريم", "فكرني بميعاد هالة بكرة", "خلي المصروف ٥٠ جنيه",
      "شوف الميزانية وقولي معايا كام", "ابعت لكريم ٥٠٠ جنيه", "قول لكريم إن الغدا جاهز", "عايز أشتري هدية لهالة", "خلي بالك من كريم", "ابغى اسجل مصروف",
      "كلم كريم وقوله اني زعلانة", "نبي نطلع البر الجمعة", "لو كلمت كريم يجيب عيش هزعل",
      "قول لهالة تاخد بالها من نفسها",
    ]
  ) assertEquals(read(said, HOME), null, said);
});

Deno.test("who is at home is read only when somebody may be asked something", () => {
  for (const said of ["صرفت ٥٠ قهوة", "عايز أسجل ٢٠٠ جنيه بنزين", "عايز أشتري هدية", "إزيك يا زاد", "معايا كام", "محتاج لبن وجبنة", "نبي نطلع البر", "ابغى اسجل مصروف"]) {
    assert(!mayOrder(said), said);
  }
  for (const said of ["عايزين طارق يجيب الكتب", "قول لكريم يجيب عيش", "طرش حق دلال تجيب الدوا"]) assert(mayOrder(said), said);
});

Deno.test("Gulf call/bring verbs and قل work in multi-person orders without false triggers", () => {
  const SA = book(["سعود", "ابن"], ["ريم", "بنت"]);
  const KW = book(["جاسم", "ابن"], ["منيرة", "بنت"]);
  reads("معنا 1650 ريال، شوف سعود يشتري القهوة والهيل ويمر المغسلة ياخذ الثياب، وكلم ريم تدق على السباك وتجهز السفرة", SA, [
    "سعود: تقدر تشتري القهوة والهيل وتمر المغسلة تاخذ الثياب؟", "ريم: تقدرين تدقين على السباك وتجهزين السفرة؟",
  ], true);
  reads("نبي جاسم يمر الجمعية وييب الخبز، ومنيرة تدق على الفني وتجهز الغدا", KW, [
    "جاسم: تقدر تمر الجمعية وتيب الخبز؟", "منيرة: تقدرين تدقين على الفني وتجهزين الغدا؟",
  ], true);
  reads("قل لخالو طارق يمر الصيدلية وييب الدوا، وكلم سلمى تدق على الدكتور وتحجز موعد", SCHOOL, [
    "خالو طارق: تقدر تمر الصيدلية وتيب الدوا؟", "سلمى: تقدرين تدقين على الدكتور وتحجزين موعد؟",
  ], true);
  for (const said of ["سعود جاب تيب عشان يلزق الكرتون", "قل الحمد لله على كل حال", "ريم دق جرس الباب"]) {
    assertEquals(read(said, SA, true), null, said);
  }
});

Deno.test("B.5: reminders after a relative's name produce reminder asks and expose preamble around", () => {
  const OUT = book(["فيصل", "ابن"], ["سعد", "ابن"], ["نورة", "بنت"]);
  const r = readOrders("بكرة الكشتة، فيصل تكفى جب شاي وقهوة، وسعد لا تنسى اللحم والخضار", OUT, groupOf, true);
  assert(r);
  assertEquals(r.around, "بكرة الكشتة،");
  assertEquals(r.orders.map((o) => [o.to[0].name, o.text, o.reminder ?? false, o.about]), [
    ["فيصل", "تقدر تجيب شاي وقهوة؟", false, undefined],
    ["سعد", "تقدر تجيب اللحم والخضار؟", true, "اللحم والخضار"],
  ]);

  // Egyptian single-word ماتنساش + feminine + verb-starting body
  const rEg = readOrders("كريم ماتنساش العيش والجبنة", HOME, groupOf, false);
  assertEquals(rEg?.orders.map((o) => [o.to[0].name, o.text, o.reminder, o.about]), [
    ["كريم", "تقدر تجيب العيش والجبنة؟", true, "العيش والجبنة"],
  ]);
  const rFem = readOrders("نورة لا تنسين تجيبين الحلا", OUT, groupOf, true);
  assertEquals(rFem?.orders.map((o) => [o.to[0].name, o.text, o.reminder]), [
    ["نورة", "تقدرين تجيبين الحلا؟", true],
  ]);

  // Negative: non-reminder negation stays cut off (not sent).
  const neg = readOrders("فيصل تكفى جب شاي وقهوة، وسعد ما يقدر", OUT, groupOf, true);
  assertEquals(neg?.whole, false);
  assertEquals(neg?.orders.length, 1);
  assertEquals(neg?.orders[0].to[0].name, "فيصل");
});

Deno.test("B.7: unambiguous kinship possessives turn into -ك before another person; city/medicine/after-person stay untouched", () => {
  const FAM = book(["نورة", "بنت"], ["أم سعد", "جدة"], ["سعد", "ابن"], ["كريم", "ابن"], ["هالة", "بنت"], ["سلمى", "بنت"], ["ماما", "أم"]);
  reads("نورة تجلس مع جدتها أم سعد اليوم وتعطيها دواها الساعة ٩ بالليل، وسعد عليه الخيام", FAM, [
    "نورة: تقدري تجلسي مع جدتك أم سعد اليوم وتعطيها دواها الساعة ٩ بالليل؟",
    "سعد: عليك الخيام؟",
  ]);
  // Egyptian equivalent
  const EG = book(["كريم", "ابن"], ["تيتة نادية", "جدة"], ["هالة", "بنت"]);
  reads("كريم يروح عند جدته تيتة نادية ويديها دواها، وهالة عليها العيش", EG, [
    "كريم: تقدر تروح عند جدتك تيتة نادية ويديها دواها؟",
    "هالة: عليكي العيش؟",
  ]);
  // Negatives: city جده, bare أمه, and kinship after another person stay untouched.
  reads("اسأل سعد يروح جده بكرة", FAM, ["سعد: تقدر تروح جده بكرة؟"]);
  reads("اسأل هالة تودي سلمى عند جدتها", FAM, ["هالة: تقدري تودي سلمى عند جدتها؟"]);
  reads("اسأل كريم يوصل ماما عند أختها", FAM, ["كريم: تقدر توصل ماما عند أختها؟"]);
  reads("اسأل كريم يروح عند أمه بكرة", FAM, ["كريم: تقدر تروح عند أمه بكرة؟"]);
});
