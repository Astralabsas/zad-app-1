import { assert, assertEquals } from "jsr:@std/assert@1";
import { outingRemainder, readStatedOuting } from "./outingChange.ts";

// Thursday 31 Dec 2026, 16:00 in Riyadh (+03:00).
const riyadhThu = { date: "2026-12-31", time: "16:00", time_zone: "Asia/Riyadh", utc_offset: "+03:00" };
// Monday 9 Mar 2026, 10:00 in Cairo (+02:00).
const cairoMon = { date: "2026-03-09", time: "10:00", time_zone: "Africa/Cairo", utc_offset: "+02:00" };

Deno.test("readStatedOuting / outingRemainder: exam words", () => {
  const said = "يا زاد بكرة الجمعة عندنا كشتة بروضة التنهات ونمشي الساعة ٧ الصبح معنا ١٢٠٠ ريال";
  const res = outingRemainder(said, riyadhThu);
  assert(res !== null);
  assertEquals(res.outing, {
    title: "كشتة بروضة التنهات",
    place_label: "روضة التنهات",
    starts_at: "2027-01-01T04:00:00.000Z",
    kind: "personal",
  });
  assert(res.leftWords.length <= 2, `leftWords=${JSON.stringify(res.leftWords)}`);
  assertEquals(readStatedOuting(said, riyadhThu), res.outing);
});

Deno.test("readStatedOuting: medicine dose hour is never picked", () => {
  const full =
    "يا زاد بكرة الجمعة عندنا كشتة بروضة التنهات ونمشي الساعة ٧ الصبح معنا ١٢٠٠ ريال ونورة تجلس مع جدتها أم سعد اليوم وتعطيها دواها الساعة ٩ بالليل";
  const res = readStatedOuting(full, riyadhThu);
  assert(res === null || res.starts_at !== "2027-01-01T18:00:00.000Z");
  assertEquals(res, null);

  // Also a single-time medicine-dose appointment must return null.
  assertEquals(readStatedOuting("بكرة عندنا ميعاد دواها الساعة ٩ بالليل", riyadhThu), null);
});

Deno.test("readStatedOuting / outingRemainder: Egyptian words", () => {
  const said = "بكرة عندنا خروجة في حديقة الأزهر وهننزل الساعة ٨ الصبح معنا ٥٠٠ جنيه";
  const res = outingRemainder(said, cairoMon);
  assert(res !== null);
  assertEquals(res.outing, {
    title: "خروجة في حديقة الأزهر",
    place_label: "حديقة الأزهر",
    starts_at: "2026-03-10T06:00:00.000Z",
    kind: "personal",
  });
  assert(res.leftWords.length <= 2, `leftWords=${JSON.stringify(res.leftWords)}`);
});

Deno.test("readStatedOuting: no place, لل prep, and bare appointment topic", () => {
  assertEquals(readStatedOuting("بكرة عندنا عزومة الساعة ٨ بالليل", cairoMon), {
    title: "عزومة",
    place_label: null,
    starts_at: "2026-03-10T18:00:00.000Z",
    kind: "personal",
  });
  assertEquals(readStatedOuting("بكرة عندنا كشتة للبر الساعة ٧ الصبح", riyadhThu), {
    title: "كشتة للبر",
    place_label: "البر",
    starts_at: "2027-01-01T04:00:00.000Z",
    kind: "personal",
  });
  assertEquals(readStatedOuting("بكرة عندنا ميعاد صيانة السيارة الساعة ١٠ الصبح", cairoMon), {
    title: "ميعاد صيانة السيارة",
    place_label: null,
    starts_at: "2026-03-10T08:00:00.000Z",
    kind: "personal",
  });
});

Deno.test("outingRemainder preserves unrelated preamble/orders in leftWords", () => {
  const said = "بكرة عندنا كشتة بروضة التنهات ونمشي الساعة ٧ الصبح واسأل فهد يجيب التمر";
  const res = outingRemainder(said, riyadhThu);
  assert(res !== null);
  assert(res.leftWords.length > 2, `expected unrelated words, got ${JSON.stringify(res.leftWords)}`);
});

Deno.test("readStatedOuting: negatives must return null", () => {
  const negatives = [
    "بكرة عندنا كشتة الساعة ٧ الصبح؟",
    "بكرة عندنا كشتة الساعة ٧ الصبح ههه 😂",
    "لو بكرة عندنا كشتة الساعة ٧ الصبح هنمشي بدري",
    "إذا بكرة عندنا خروجة الساعة ٨ الصبح قولّي",
    "أمس كان عندنا كشتة الساعة ٧ الصبح",
    "كان عندنا طلعة الجمعة الساعة ٧ الصبح",
    "كل جمعة عندنا كشتة الساعة ٧ الصبح",
    "بكرة مفيش كشتة الساعة ٧ الصبح",
    "الطلعة بكرة الساعة ٧ الصبح اتلغت",
    "عندنا كشتة بروضة التنهات الساعة ٧ الصبح",
    "الأسبوع الجاي عندنا كشتة الساعة ٧ الصبح",
    "بكرة الاثنين عندنا كشتة الساعة ٧ الصبح",
    "بكرة عندنا كشتة بروضة التنهات",
    "بكرة عندنا طلعة الساعة ٧",
    "بكرة عندنا طلعة الساعة ٧ الصبح والرجعة الساعة ٥ العصر",
    "بكرة عندنا كشتة بروضة التنهات الساعة ٧ الصبح ماحدش يعرف",
    "خلونا نأخر الطلعة للساعة ١٠ الصبح ونروح شعيب الطوقي بدالها",
  ];
  for (const s of negatives) {
    assertEquals(readStatedOuting(s, riyadhThu), null, s);
  }
});
