// The live trial of 27/12 (a made-up family, Sunday 27 Dec 2026, Cairo): the exact sentences that failed.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { offerToAsk } from "./familyQuestion.ts";
import { forcedIntentTool } from "./forcedIntent.ts";
import { intentToolHints, unbackedRelayClaim, unbackedWriteClaim, withoutRelayClaims } from "./specialists.ts";
import { freshContext, validateRelayToPartner } from "./validators.ts";
import { lastChanceAllowed, SILENT_WRITE_TOOLS } from "./receipts.ts";
import { saidCategory } from "./execTransactions.ts";
import { fixRelativeDay } from "./noGuess.ts";

const OFFER = "تحب أبعت لهم في شات العيلة يسألوا مين يقدر يوصل ماما نادية؟";
const ASK_OFFER = offerToAsk(["هالة", "مريم", "ماما نادية"], "مين يقدر يوصلني بكرة؟");
const NAMES = ["هالة", "مريم", "ماما نادية"];
const relays = (message: string, prior: string) => intentToolHints(message, prior).includes("relay_to_partner");
const allowed = (said: string, asked: string) =>
  (validateRelayToPartner({ to: "هالة", text: said }, {} as never, { ...freshContext("u"), said, asked }) as { ok: boolean }).ok;

Deno.test("1: a new question to Zad is neither consent nor message text", () => {
  for (const [said, prior] of [["هالة وراها إيه بكرة الصبح؟", OFFER], ["هالة وراها ايه بكره الصبح", OFFER], ["إيه الخطة لبكرة؟", ASK_OFFER], ["لا خلاص", OFFER]]) {
    assert(!relays(said, prior), said);
    assertEquals(forcedIntentTool(said, intentToolHints(said, prior)), null, said);
  }
  assert(!allowed("هالة وراها إيه بكرة الصبح؟", OFFER), "the model may not send either");
  assert(!allowed("إيه الخطة لبكرة؟", ASK_OFFER));
});

Deno.test("1: a yes, a dictated text and a direct request still send", () => {
  for (const [said, prior] of [
    ["آه ابعت", OFFER], ["أيوه", OFFER], ["أنا هتأخر نص ساعة", "أبعتلها إيه؟"], ["هتيجي امتى؟", "أبعتلها إيه؟"],
    ["ابعت لمريم إن الغدا جاهز", ""],
  ]) {
    assert(relays(said, prior), said);
    assert(allowed(said, prior), said);
  }
  assert(allowed("اسأل هالة هتيجي امتى؟", ""));
});

Deno.test("1: a claim on a question is cut out; the answer stays, with no not-sent reply", () => {
  const reply = "بكرة عندكم دكتور الساعة ١٠. هسأل هالة ومريم.";
  assert(unbackedRelayClaim("إيه الخطة لبكرة؟", reply, ASK_OFFER, NAMES));
  assertEquals(withoutRelayClaims("إيه الخطة لبكرة؟", reply, ASK_OFFER, NAMES), "بكرة عندكم دكتور الساعة ١٠.");
  assertEquals(withoutRelayClaims("هالة وراها إيه بكرة الصبح؟", "وصّلت الرسالة. هالة عندها شغل.", OFFER, NAMES), "هالة عندها شغل.");
  // A request is not a question to Zad: the old path (ask now, or say it did not go) stays.
  assertEquals(withoutRelayClaims("اسأل هالة هتيجي امتى؟", "هسأل هالة.", "", NAMES), null);
});

Deno.test("2: «تمام، اتعملت.» never comes from a write the customer cannot see", () => {
  assert(unbackedWriteClaim("أنا فاضية بكرة من ١٠ الصبح ل ٢ الضهر", "تمام، سجلت إنك فاضية بكرة."));
  for (const tool of SILENT_WRITE_TOOLS) assert(!lastChanceAllowed(tool), tool);
  assert(lastChanceAllowed("remember") && lastChanceAllowed("add_appointment") && !lastChanceAllowed("relay_to_partner"));
});

Deno.test("3: the model's thinking is not a category", () => {
  // «جبت المية بـ ١٤٠ جنيه كاش، بس لسه ماجبتش دوا ماما»
  assertEquals(saidCategory("المفترض تروح الفواتير أو المشتريات بس سي"), null);
  for (const c of ["فواتير", " أكل وشرب ", "مصاريف مدرسة الولاد"]) assertEquals(saidCategory(c), c.trim());
  assertEquals(saidCategory(undefined), null);
});

Deno.test("4: the weekday beside النهارده/بكرة is the account's", () => {
  const fix = (s: string) => fixRelativeDay(s, "2026-12-27");
  assertEquals(fix("بكرة الأحد من 9 الصبح لـ9 بالليل؟"), "بكرة الإثنين من 9 الصبح لـ9 بالليل؟");
  assertEquals(fix("النهارده يوم الاتنين"), "النهارده يوم الأحد");
  assertEquals(fix("الأحد بكرة"), "الإثنين بكرة");
  assertEquals(fix("بعد بكرة الأحد"), "بعد بكرة الثلاثاء");
  for (const s of [
    "الأحد الجاي", "بكرة الأحد الجاي", "بكرة أو الأحد", "قلت «بكرة الأحد» صح؟", "النهارده الأحد بكرة الاتنين", "بكرة الحد الأقصى",
  ]) assertEquals(fix(s), s);
});
