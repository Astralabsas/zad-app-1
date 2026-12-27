// The exam of «آه»: a yes to the day plan also does the caller's own part, through the chat's own tools.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import { appt, day, family, milk, MOM } from "./familyDayFixture.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");
const DENTIST = "دكتور أسنان", WORDS = "عندي دكتور أسنان الساعة 5 بـ300";
const said = (more = {}) => ({ appointments: [{ title: DENTIST, at: "17:00", cost: 300, ...more }] });
const clash = [appt("الجيم", "17:00"), appt("دكتور القلب", "17:00", { kind: "medical" })];

Deno.test("1. what the customer said is recorded at its own hour, with its cost, and nothing before the yes", async () => {
  const f = family({}), shown = await f.plan(said(), WORDS);
  assertMatch(shown, /نصيب العميل لو وافق: يتسجّل «دكتور أسنان» الساعة/);
  assertEquals(f.did, []);
  const t = await f.yes(shown, said());
  assertEquals(f.did.map((d) => d.tool), ["add_appointment"], t);
  const { title, starts_at, expected_cost, kind } = f.did[0].input;
  assertEquals([title, starts_at, expected_cost, kind], [DENTIST, `${day}T15:00:00.000Z`, 300, "medical"]);
  assertStringIncludes(t, "نصيب العميل اتنفّذ");
  assertStringIncludes(t, "مااتبعتش حاجة لحد");
});

Deno.test("2. the caller's movable appointment is moved, the doctor stays", async () => {
  const f = family({ appts: clash }), shown = await f.plan();
  assertMatch(shown, /نصيب العميل لو وافق: يتنقل «الجيم»/);
  await f.yes(shown);
  assertEquals(f.did.map((d) => [d.tool, d.input.appointment_id]), [["update_appointment", clash[0].id]]);
  assert(f.did[0].input.starts_at !== `${day}T15:00:00.000Z`);
});

Deno.test("3. another adult's appointment is theirs: sent to them, never moved or recorded here", async () => {
  const f = family({ appts: [appt("كوافير", "17:00", { for_person: "ماما" })] }), shown = await f.plan();
  assert(!shown.includes("نصيب العميل"), shown);
  await f.yes(shown);
  assertEquals([f.did, f.sentTo()], [[], [MOM]]);
});

Deno.test("4. what the home runs out of goes on the list, once", async () => {
  const f = family({ appts: [appt("مشوار", "17:00")], stock: [milk] });
  await f.yes(await f.plan());
  assertEquals(f.did.map((d) => [d.tool, d.input.item_name]), [["add_shopping_item", "لبن"]]);
  const listed = family({ appts: [appt("مشوار", "17:00")], stock: [milk], list: ["لبن"] });
  assert(!(await listed.plan()).includes("على قايمة الشرا"));
});

Deno.test("5. a refused step is said with its reason, and the rest is done", async () => {
  const f = family({ stock: [milk], refuses: "add_appointment" });
  const t = await f.yes(await f.plan(said(), WORDS), said());
  assertMatch(t, /مااتنفّذش: يتسجّل «دكتور أسنان»[^\n]*الباب رفض/);
  assertMatch(t, /اتنفّذ: «لبن» على قايمة الشرا/);
});

Deno.test("6. a changed part changes the key, so an old yes does nothing", async () => {
  const f = family({}), shown = await f.plan(said(), WORDS), words = "لا خليه الساعة 6";
  await f.plan(said({ at: "18:00" }), words);
  assertMatch(await f.yes(shown, said({ at: "18:00" })), /الخطة اتغيّرت/);
  assertEquals(f.did, []);
});

Deno.test("7. both together: the caller's part is done and the other adult is asked", async () => {
  const f = family({ appts: [appt("كوافير", "11:00", { for_person: "ماما" })] }), shown = await f.plan(said(), WORDS);
  assertMatch(shown, /ويتنفّذ نصيبه هو/);
  const t = await f.yes(shown, said());
  assertEquals([f.did.map((d) => d.tool), f.sentTo()], [["add_appointment"], [MOM]], t);
});
