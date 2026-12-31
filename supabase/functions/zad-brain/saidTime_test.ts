import { assertEquals } from "jsr:@std/assert@1";
import { asksToRing, correctedStart, saidTime, statedStart } from "./saidTime.ts";

const at = (time: string) => ({ date: "2026-03-10", time, utc_offset: "+02:00" });
/** الوقت بتوقيت العميل: "10 14:00". */
const local = (words: string, time = "08:13") => {
  const said = saidTime(words, at(time));
  return said && new Date(Date.parse(said.iso) + 2 * 3_600_000).toISOString().slice(8, 16).replace("T", " ");
};

Deno.test("relative words", () => {
  assertEquals(local("أظبط المنبه بعد دقيقة", "07:56"), "10 07:57");
  assertEquals(local("صحيني بعد ساعتين"), "10 10:13");
  assertEquals(local("كمان ١٠ دقايق"), "10 08:23");
  assertEquals(local("فكرني بعد نص ساعة"), "10 08:43");
  assertEquals(local("بعد ساعة ونص"), "10 09:43");
  assertEquals(local("فكرني كمان 5 د وبعدين كل ساعة"), "10 08:18");
});

Deno.test("an hour alone is the next time a 12-hour clock shows it", () => {
  for (const words of ["الغي و صحيني 2", "بقولك 2", "الساعة 2", "صحيني ٢"]) assertEquals(local(words), "10 14:00", words);
  assertEquals(local("صحيني 7", "23:00"), "11 07:00");
  assertEquals(local("8:30"), "10 08:30");
  assertEquals(local("الساعة 2 ونص"), "10 14:30");
  assertEquals(local("الساعة 15"), "10 15:00");
});

Deno.test("an hour with a part of the day", () => {
  assertEquals(local("٢ الضهر"), "10 14:00");
  assertEquals(local("صحيني ٧ الصبح"), "11 07:00");
  assertEquals(local("٢ بالليل"), "11 02:00");
  assertEquals(local("الساعة 5 العصر"), "10 17:00");
});

Deno.test("no time, two times or a named day leave the model's time", () => {
  for (
    const words of [
      "ازيك عامل ايه",
      "اشتريت 2 كيلو رز",
      "صرفت ٥٠ على المواصلات",
      "فكرني اشتري لبن",
      "عندي ٣ عيال",
      "صحيني 2 و 3",
      "فكرني الساعة 2 و الساعة 4",
      "صحيني بكرة 7",
      "عندي ميعاد الخميس الساعة ١١",
      "فكرني قبلها بساعة",
      "صحيني كل يوم 7",
      "مرنش بصوت",
    ]
  ) assertEquals(local(words), null, words);
});

Deno.test("corrected start", () => {
  const night = "2026-03-11T00:00:00.000Z";
  assertEquals(correctedStart(night, "الساعة 2", at("08:13")), "2026-03-10T12:00:00.000Z");
  assertEquals(correctedStart(night, "تمام", at("08:13")), night);
  const thursday = "2026-03-12T15:00:00.000Z";
  assertEquals(correctedStart(thursday, "الساعة 5", at("08:13")), thursday);
  const tomorrow = "2026-03-11T15:00:00.000Z";
  assertEquals(correctedStart("2026-03-11T14:00:00.000Z", "خليه الساعة 4", at("10:00"), tomorrow), "2026-03-11T14:00:00.000Z");
});

Deno.test("ringing is asked for in this message or the one a short follow-up answers", () => {
  assertEquals(asksToRing("الغي و صحيني 2", ""), true);
  assertEquals(asksToRing("الساعة 2", "صحيني 2\nالساعة 2"), true);
  assertEquals(asksToRing("فكرني بالبنك الساعة 2", ""), false);
});

// السبت ٢٦ ديسمبر ٢٠٢٦، ٧:٢٤ بالليل في القاهرة.
const saturday = { date: "2026-12-26", time: "19:24", utc_offset: "+02:00" };
const wednesday = "2026-12-30T13:00:00+02:00";
const moved = (words: string, model = wednesday, existing?: string) => correctedStart(model, words, saturday, existing);

Deno.test("a named day beats the model's date", () => {
  const real = "عندي مقابلة شغل يوم الاتنين الساعة ١ الضهر، ومش عايزة حد في البيت يعرف بيها";
  assertEquals(moved(real), "2026-12-28T11:00:00.000Z");
  const right = "2027-01-04T13:00:00+02:00";
  assertEquals(moved(real, right), right);
  assertEquals(moved("الاتنين الساعة ١"), "2026-12-28T11:00:00.000Z");
  // النهارده السبت: ٩ بالليل لسه جاية، و٩ الصبح فاتت.
  assertEquals(moved("السبت الساعة ٩ بالليل"), "2026-12-26T19:00:00.000Z");
  assertEquals(moved("السبت الساعة ٩ الصبح"), "2027-01-02T07:00:00.000Z");
  assertEquals(moved("بكرة عندي دكتور"), "2026-12-27T11:00:00.000Z");
  assertEquals(moved("بعد بكرة"), "2026-12-28T11:00:00.000Z");
  assertEquals(moved("Cumartesi günü saat 21:00"), "2026-12-26T19:00:00.000Z");
  assertEquals(moved("Pazartesi"), "2026-12-28T11:00:00.000Z");
});

Deno.test("an unclear day leaves the model's date", () => {
  for (
    const words of [
      "فكرني اخد الدوا الاتنين",
      "عديت الحد",
      "الخميس او الجمعة",
      "الخميس الأسبوع الجاي",
      "الخميس اللي بعده",
      "كل خميس",
      "الاثنين ٢٨/١٢",
      "الاتنين يوم ٢٨",
      "فكرني قبل الخميس",
      "على غدا مع صحابي",
    ]
  ) assertEquals(moved(words), wednesday, words);
});

Deno.test("an update moves to the day said, not away from the day that names it", () => {
  const monday = "2026-12-28T13:00:00+02:00";
  assertEquals(moved("خليه الخميس الساعة ٥", "2026-12-30T17:00:00+02:00", monday), "2026-12-31T15:00:00.000Z");
  // «ميعاد الاتنين» هو الميعاد نفسه، والموديل نقله ليوم تاني.
  assertEquals(moved("ميعاد يوم الاتنين خليه متأخر", wednesday, monday), wednesday);
});

Deno.test("tomorrow paired with the matching weekday is one unambiguous day", () => {
  const thursday = { date: "2026-12-31", time: "16:00", utc_offset: "+03:00" };
  assertEquals(statedStart("بكرة الجمعة الساعة ٧ الصبح", thursday), "2027-01-01T04:00:00.000Z");
  assertEquals(statedStart("بعد بكرة السبت الساعة ٩ الصبح", thursday), "2027-01-02T06:00:00.000Z");
  // Egyptian variant on Monday -> Tuesday 08:00.
  const monday = { date: "2026-03-09", time: "10:00", utc_offset: "+02:00" };
  assertEquals(statedStart("بكرة التلات الساعة ٨ الصبح", monday), "2026-03-10T06:00:00.000Z");
  // Contradicting weekday -> null.
  assertEquals(statedStart("بكرة الاثنين الساعة ٧ الصبح", thursday), null);
});
