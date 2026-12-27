// The live trial of 27/12 (a made-up family, Sunday 27 Dec 2026, Cairo): the exact sentences that failed.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { offerToAsk } from "./familyQuestion.ts";
import { forcedIntentTool } from "./forcedIntent.ts";
import { intentToolHints, mayRelay, mayRemind, RELAY_NOT_SENT_REPLY, unbackedRelayClaim, unbackedWriteClaim, withoutRelayClaims } from "./specialists.ts";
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

// The owner's rule: nothing goes to the family without a request or a yes. The model called the tool by itself on 27/12.
Deno.test("1: no message leaves without the customer's own request or yes", () => {
  // After an offer, only a yes is a yes.
  for (const said of [
    "جبت المية بـ ١٤٠ جنيه كاش", "أنا تعبان النهارده", "المدير رخم أوي النهارده", "تمام، أنا هوصلها بنفسي", "خلاص مريم هتوصلها", "طب استنى شوية",
    "مش دلوقتي", "بعدين", "عندي خبر حلو، اترقيت", "كلمة السر إيه", "قولي هالة وراها إيه بكرة", "قوللي هالة فاضية ولا لأ", "عايز أسأل حاجة",
    "خلي بالك يوم الاتنين عندي دكتور", "تعرف هالة راجعة امتى؟", "أبعتلها إيه؟", "خليها يوم الخميس", "قلة النوم تعباني",
  ]) {
    for (const prior of [OFFER, ASK_OFFER, "صباح الخير", ""]) {
      assert(!mayRelay(said, prior, "هالة"), `${said} | ${prior}`);
      assertEquals(forcedIntentTool(said, intentToolHints(said, prior)) === "relay_to_partner", false, said);
    }
  }
  for (const said of ["آه", "أيوه ابعت", "ماشي", "تمام، ابعتلهم", "أيوه اسألهم يا زاد", "ياريت", "ok"]) {
    for (const prior of [OFFER, ASK_OFFER]) assert(mayRelay(said, prior, "هالة"), `${said} | ${prior}`);
  }
  for (const said of ["آه", "ماشي", "ياريت", "ok"]) assert(!mayRelay(said, "تحب أحجزلك ميعاد مع الدكتور؟", "هالة"), `a yes to something else: ${said}`);
  // A request in the message itself, whatever came before it.
  for (const [said, to] of [
    ["قول لماما إني هتأخر", "ماما"], ["ابعت لهالة إن الغدا جاهز", "هالة"], ["قولها تجيب عيش", "هالة"], ["اسأل هالة هتيجي امتى؟", "هالة"], ["اسألهم مين فاضي", "هالة، مريم"],
    ["كلم مريم شوفها فين", "مريم"], ["طمّن ماما إني وصلت", "ماما نادية"], ["بلّغ العيلة إن الغدا الساعة ٣", "العيلة"], ["خلي هالة تجيب عيش", "هالة"],
    ["ممكن تبعت لمراتي إني جاي؟", "هالة"], ["شوف هالة فاضية ولا لأ", "هالة"], ["Can you tell Hala I'm late?", "هالة"], ["Hala'ya geç kalacağımı söyle", "هالة"],
  ]) assert(mayRelay(said, "", to), said);
  // Zad asked what to send or to whom, or said it did not go yet: the answer completes it, and another matter does not.
  assert(mayRelay("موني", "أكيد، أبعت الرسالة لمين؟", "موني") && mayRelay("أنا هتأخر نص ساعة", "أقول لهالة إيه بالظبط؟", "هالة"));
  assert(mayRelay("هالة", "الرسالة **لسه مااتبعتتش**: تقصد مين — هالة، مريم؟", "هالة") && mayRelay("زي ما كتبتها", "الرسالة **لسه مااتبعتتش**: أبعتها كده: «…»، ولا زي ما كتبتها؟", "هالة"));
  assert(!mayRelay("المدير رخم أوي النهارده", RELAY_NOT_SENT_REPLY, "هالة"));
  for (const said of ["let me see my spending", "send me the report", "can you tell me my balance?", "bana söyle"]) assert(!mayRelay(said, "", "هالة"), said);
});

Deno.test("1: a reminder or an errand for someone needs the same request or yes", () => {
  for (const said of ["ماما عندها معاد دكتور بكرة الساعة ٥", "هالة وراها إيه بكرة الصبح؟", "أحمد نسي الدرس امبارح", "أنا تعبان النهارده", "فكّرني بدوا ماما الساعة ٩"]) {
    for (const prior of ["", "صباح الخير", OFFER]) assert(!mayRemind(said, prior, "هالة"), `${said} | ${prior}`);
  }
  for (const said of ["فكّر أحمد بالدرس الساعة ٥", "محتاجين لبن", "هات لبن ب ١٢٠ جنيه", "خلي أحمد ينزل الزبالة", "اظبط منبه لأحمد ٧ الصبح"]) assert(mayRemind(said, "", "أحمد"), said);
  for (const said of ["أيوه", "أفكّره", "منبه", "أحمد", "أيوه لسه عايزها", "زي ما هو", "الساعة ٥", "بكرة الصبح"]) assert(mayRemind(said, "أفكّر أحمد بالدرس، ولا أحطله منبه؟", "أحمد"), said);
  assert(!mayRemind("أنا تعبان النهارده", "أفكّر أحمد بالدرس، ولا أحطله منبه؟", "أحمد") && !mayRemind("لا بلاش", "أفكّر أحمد بالدرس؟", "أحمد"));
});

Deno.test("1: a claim on a question is cut out; the answer stays, with no not-sent reply", () => {
  const reply = "بكرة عندكم دكتور الساعة ١٠. هسأل هالة ومريم.";
  assert(unbackedRelayClaim("إيه الخطة لبكرة؟", reply, ASK_OFFER, NAMES));
  assertEquals(withoutRelayClaims("إيه الخطة لبكرة؟", reply, ASK_OFFER, NAMES), "بكرة عندكم دكتور الساعة ١٠.");
  assertEquals(withoutRelayClaims("هالة وراها إيه بكرة الصبح؟", "وصّلت الرسالة. هالة عندها شغل.", OFFER, NAMES), "هالة عندها شغل.");
  // A request is not a question to Zad: the old path (ask now, or say it did not go) stays.
  assertEquals(withoutRelayClaims("اسأل هالة هتيجي امتى؟", "هسأل هالة.", "", NAMES), null);
  // What really happened stays, word for word.
  assertEquals(withoutRelayClaims("مين هيوصلها؟", "سألت هالة ولسه ماردتش. هسأل مريم كمان.", "", NAMES, true), "سألت هالة ولسه ماردتش.");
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
    "الأحد الجاي", "طول اليوم السبت", "بكرة الأحد الجاي", "بكرة أو الأحد", "قلت «بكرة الأحد» صح؟", "النهارده الأحد بكرة الاتنين", "بكرة الحد الأقصى",
  ]) assertEquals(fix(s), s);
});
