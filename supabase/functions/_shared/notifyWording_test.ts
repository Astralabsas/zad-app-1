// Exam: what each account reads when the real builders' text goes through the shared exit.
import { assertEquals } from "jsr:@std/assert@1";
import { inDialect } from "./gulfWording.ts";
import type { DialectCode } from "./dialect.ts";
import { wordNotice } from "./notifyWording.ts";
import { askOwnerText, declinedText, relayAnswerText } from "./agentAskText.ts";
import { errandNotice } from "./errandNotice.ts";
import { SHORTAGE_TITLE, TRAVEL_MEDICINE_MESSAGE, TRAVEL_MEDICINE_TITLE } from "./or/pharmacyShortage.ts";
import { memberNoticeText, memberRestockText } from "../zad-brain/familyMedicine.ts";
import { proposalPushText } from "../zad-brain/push.ts";

const NAMES = ["سارة", "بنادول", "حليب كامل الدسم", "عايز عيش بكرة"];
const [who, med, item, typed] = NAMES;
const added = memberNoticeText(who, [med], [med]);
const bank = (d: DialectCode) =>
  proposalPushText({ amount: 50, currency: "SAR", merchant_name: "Panda" }, d === "EN" ? "en" : d === "TR" ? "tr" : "ar");
const CASES: Record<string, (d: DialectCode) => string> = {
  shortageTitle: () => SHORTAGE_TITLE,
  travelTitle: () => TRAVEL_MEDICINE_TITLE,
  travelBody: () => TRAVEL_MEDICINE_MESSAGE,
  addedTitle: () => added.title,
  addedBody: () => added.body,
  restockBody: () => memberRestockText(who, [med]).body,
  ask: () => askOwnerText(who, "المشتريات", typed),
  relayAnswer: () => relayAnswerText(who, typed),
  declined: () => declinedText(who),
  acceptedTitle: () => `${who} وافق`,
  errandDeclined: () => errandNotice({ status: "declined", runner: who, item }, "eg")!,
  errandNoAnswer: () => errandNotice({ status: "expired", runner: who, item }, "eg")!,
  bankTitle: (d) => bank(d).title,
  bankBody: (d) => bank(d).body,
};

function ok(out: string, d: DialectCode, original: string): boolean {
  if (NAMES.some((n) => original.includes(n) && !out.includes(n))) return false; // typed text stays as typed
  const own = NAMES.reduce((t, n) => t.replaceAll(n, ""), out);
  if (d === "EN" || d === "TR") return !/[ء-ي]/.test(own);
  if (/[A-Za-zğışçöüİ]{2,}\s+[A-Za-zğışçöüİ]{2,}\s+[A-Za-zğışçöüİ]{2,}/.test(own)) return false;
  return d !== "SA" || inDialect(own, "SA") === own;
}

for (const d of ["EG", "SA", "EN", "TR"] as const) {
  Deno.test(`notifications for a ${d} account`, () => {
    const bad = Object.entries(CASES).filter(([, make]) => !ok(wordNotice(make(d), d, NAMES), d, make(d))).map(([k]) => k);
    console.log(`${d}: ${Object.keys(CASES).length - bad.length}/${Object.keys(CASES).length}`, bad.join(" "));
    assertEquals(bad, []);
  });
}

Deno.test("a second pass changes nothing", () => {
  for (const d of ["EG", "SA", "EN", "TR"] as const) {
    for (const [name, make] of Object.entries(CASES)) {
      const once = wordNotice(make(d), d, NAMES);
      assertEquals(wordNotice(once, d, NAMES), once, `${d} ${name}`);
    }
  }
});

Deno.test("typed text that looks like Zad's own sentence stays", () => {
  for (const typed of ["سارة وافق", "دواءك قرب يخلص", "أنا عايز حاجة دلوقتي"]) {
    for (const d of ["EG", "SA", "EN", "TR"] as const) assertEquals(wordNotice(typed, d, [typed]), typed);
  }
});

Deno.test("car reminder and nearby restock titles localize for Saudi, English and Turkish, and Arabic notices render Arabic currency", () => {
  assertEquals(wordNotice("زاد بيفكّرك بالعربية", "SA"), "زاد بيفكّرك بالسيارة");
  assertEquals(wordNotice("زاد بيفكّرك بالعربية", "EN"), "Car reminder from Zad");
  assertEquals(wordNotice("زاد بيفكّرك بالعربية", "TR"), "Zad'dan araç hatırlatması");
  assertEquals(wordNotice("ناقصك حاجة وقريبة منك", "SA"), "ناقصك شي وقريبة منك");
  assertEquals(wordNotice("ناقصك حاجة وقريبة منك", "EN"), "Something you need is nearby");
  assertEquals(wordNotice("ناقصك حاجة وقريبة منك", "TR"), "İhtiyacın olan bir şey yakınında");
  assertEquals(wordNotice("فاضل 500 SAR على آخر الدورة", "SA"), "باقي 500 ريال على آخر الدورة");
  assertEquals(wordNotice("Charged 50 SAR — was it you?", "EN"), "Charged 50 SAR — was it you?");
});
