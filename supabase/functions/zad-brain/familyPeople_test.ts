// The everyone exam: the day plan for a caller with no home on Zad, and for the people a home knows who have no account.
// Same made-up family and real tool as familyCompound_test.ts. Nothing here is a real customer.
// Score before the change (25 Dec 2026): 1/10 (only 8, the member who has an account). After: 10/10.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import { appt, errands, family, GRAN, KID, MED, MOM, type Row } from "./familyDayFixture.ts";

const DENTIST = "دكتور الأسنان";
const goal = (son = "ابني", more: Row = {}) => ({
  appointments: [{ title: DENTIST, at: "17:00", for_person: son }], needs: [{ name: MED, kind: "medicine", for_person: "أمي" }], available: 800,
  car_with: "مراتي", ...more,
});
const GOAL = "ابني عنده دكتور أسنان الساعة 5 ومراتي واخدة العربية ودوا أمي خلص ومعايا 800 لحد القبض، أعمل إيه؟";
const tells = (t: string) => t.split("\n").filter((l) => l.startsWith("بلّغ "));
const planned = (t: string) => assert(!t.startsWith("مرفوض"), t);

Deno.test("1. no home on Zad: the whole sentence still gets a plan, and the wife's part is one line to tell her", async () => {
  const f = family({ solo: true, available: null }), t = await f.plan(goal(), GOAL);
  planned(t);
  assertMatch(t, new RegExp(`ابنك[^\\n]*${DENTIST}[^\\n]*5:00 م[^\\n]*مراتك`));
  assertEquals(errands(t).length, 1, t);
  assertStringIncludes(t, "800");
  assertEquals(tells(t).length, 1, t);
  assertMatch(tells(t)[0], /مراتك[^\n]*توصيل ابنك/);
  assert(!/أجزاء الأفراد|توصيلة خارجية|مين «/.test(t), t);
  assertEquals([f.sentTo(), f.wrote], [[], []]);
});

Deno.test("2. a yes with no home: nobody on Zad to send to, and the words to pass on", async () => {
  const f = family({ solo: true, available: null }), shown = await f.plan(goal(), GOAL), t = await f.yes(shown, goal());
  assertMatch(shown, /محدش منهم على زاد/);
  assertMatch(t, /مفيش حد[^\n]*على زاد/);
  assertMatch(tells(t).join("\n"), /مراتك[^\n]*توصيل ابنك/);
  assertEquals(f.sentTo(), []);
});

Deno.test("3. a home where the wife has no account: she drives, she is told by the caller, nothing is sent to her", async () => {
  const f = family({ gone: [MOM], available: null }), t = await f.plan(goal("يوسف"), GOAL);
  planned(t);
  assertMatch(t, new RegExp(`يوسف[^\\n]*${DENTIST}[^\\n]*مراتك`));
  assertMatch(tells(t).join("\n"), /مراتك[^\n]*توصيل يوسف/);
  assert(!/مين «|توصيلة خارجية/.test(t), t);
  assertEquals(f.sentTo(), []);
});

Deno.test("4. a child from the household list is driven, and never gets an errand or drives", async () => {
  const people = [{ display_name: "كريم", kind: "child" }];
  const busy = [{ who: "انا", from: "08:00", to: "23:00" }];
  const t = await family({ solo: true, people }).plan(goal("كريم", { busy }), GOAL);
  planned(t);
  assertMatch(t, new RegExp(`كريم[^\\n]*${DENTIST}[^\\n]*مراتك`));
  assert(errands(t).every((l) => !l.includes("كريم")), t);
  assert(tells(t).every((l) => !l.startsWith("بلّغ كريم")), t);
  const alone = await family({ solo: true, people }).plan({ needs: goal().needs, car_with: "كريم", busy }, GOAL);
  assert(tells(alone).every((l) => !l.startsWith("بلّغ كريم")) && errands(alone).every((l) => !l.includes("كريم")), alone);
});

Deno.test("5. the wife on the household list and «مراتي» are one person", async () => {
  const t = await family({ solo: true, people: [{ display_name: "سلمى", kind: "adult", relation: "spouse" }] })
    .plan(goal("ابني", { busy: [{ who: "زوجتي", from: "08:00", to: "09:00" }] }), GOAL);
  planned(t);
  assertMatch(t, /سلمى/);
  assert(!t.includes("مراتك"), t);
  assertEquals(tells(t).length, 1, t);
});

Deno.test("6. a distant relative and an unknown name stay a word", async () => {
  const said = { appointments: [{ title: "زيارة", at: "17:00", for_person: "ابن عمي" }], car_with: "خالي" };
  const t = await family({ solo: true }).plan(said, "ابن عمي عنده زيارة الساعة 5 وخالي واخد العربية");
  planned(t);
  assertStringIncludes(t, "ابن عمي");
  assertEquals(tells(t), []);
  assert(!/خالي (يوديه|ياخد)/.test(t), t);
});

Deno.test("7. a minor is still refused, with or without a home", async () => {
  assertMatch(await family({ solo: true, minor: true }).plan(goal(), GOAL), /^مرفوض: ده حساب طفل/);
  assertMatch(await family({ minor: true }).plan(goal(), GOAL), /^مرفوض: ده حساب طفل/);
});

Deno.test("8. «مراتي» who has an account is that account: asked in the app, no line to tell", async () => {
  const f = family({ available: null }), shown = await f.plan(goal("يوسف"), GOAL);
  assertEquals(tells(shown), [], shown);
  await f.yes(shown, goal("يوسف"));
  assertEquals(f.sentTo(), [MOM]);
});

Deno.test("9. a yes in a home with both kinds: the account is sent to, the other is told by the caller", async () => {
  const f = family({ gone: [MOM], available: null });
  const said = goal("يوسف", { appointments: [...goal("يوسف").appointments, { title: "جلسة علاج", at: "11:00", for_person: "تيتا" }] });
  const words = `${GOAL} وتيتا عندها جلسة علاج الساعة 11`, shown = await f.plan(said, words);
  assertMatch(shown, /أجزاء الأفراد: تيتا/);
  assert(!/أجزاء الأفراد: [^\n]*مراتك:/.test(shown), shown);
  const t = await f.yes(shown, said);
  assertEquals(f.sentTo(), [GRAN], t);
  assertMatch(tells(t).join("\n"), /مراتك[^\n]*توصيل يوسف/);
});

Deno.test("10. a recorded appointment for «ابني» with no home is the son said, counted once", async () => {
  const t = await family({ solo: true, appts: [appt(DENTIST, "17:00", { kind: "medical", for_person: "ابني" })] }).plan(goal(), GOAL);
  planned(t);
  assertMatch(t, /متسجّل أصلاً/);
  assertMatch(tells(t).join("\n"), /مراتك[^\n]*توصيل ابنك/);
  assert(!t.includes(KID), t);
});
