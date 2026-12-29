import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { alarmForLastReminder, asksOnlyForAlarm, bareCancel, NOT_RUNG, ringAt } from "./alarmTalk.ts";
import { NO_SURE_LINK, withoutInventedLinks } from "./dealLink.ts";
import type { AlarmSender } from "./nativeAlarm.ts";
import { takenNotVisited } from "./scheduleGuard.ts";

Deno.test("an alarm and nothing else is for the reminder just saved", () => {
  for (const m of ["لا، بمنبه واظبطه", "اظبط المنبه", "عاوز منبه", "خليه بمنبه", "حط منبه عليه", "ابغى منبه"]) assert(asksOnlyForAlarm(m), m);
  for (
    const m of ["اظبط المنبه الساعة 7", "اظبط المنبه بكره", "مش عاوز منبه", "شيل المنبه", "المنبه يرن ليه", "المنبه مرنش", "فكرني بالبنك الساعة 2",
      "اظبط المنبه على صلاة الفجر", "اشتري منبه", "عاوز اشتري منبه", "حط تذكير دوا", "المنبه"]
  ) assert(!asksOnlyForAlarm(m), m);
});

function fake(appointments: Array<Record<string, unknown>>) {
  const asked: string[] = [];
  const from = (table: string) => {
    asked.push(table);
    const rows = table === "zad_appointments" ? appointments : table === "zad_fcm_tokens" ? [{ token: "t" }] : [];
    // deno-lint-ignore no-explicit-any
    const q: any = new Proxy({}, {
      get: (_t, k) => k === "then" ? (ok: (v: unknown) => void) => ok({ data: rows, error: null })
        : k === "maybeSingle" ? () => Promise.resolve({ data: rows[0] ?? null, error: null }) : () => q,
    });
    return q;
  };
  // deno-lint-ignore no-explicit-any
  return { sb: { from } as any, asked };
}
const phone = (ok: boolean): AlarmSender => ({ configured: () => true, send: () => Promise.resolve(ok ? "ok" : "failed") });
const no = () => Promise.resolve(false), cairo = () => Promise.resolve("Africa/Cairo");
const soon = [{ title: "تذكير دوا", starts_at: new Date(Date.now() + 90_000).toISOString() }];

Deno.test("the follow-up sends the alarm, or says plainly that the phone did not get it", async () => {
  const say = (rows: Array<Record<string, unknown>>, sent: boolean, on: boolean) =>
    alarmForLastReminder(fake(rows).sb, "u", "لا، بمنبه واظبطه", cairo, no, phone(sent), on);
  assertStringIncludes((await say(soon, true, true))!, "بعتّ المنبه لموبايلك على «تذكير دوا»");
  assertStringIncludes((await say(soon, true, false))!, NOT_RUNG);
  assertStringIncludes((await say(soon, false, true))!, NOT_RUNG);
  assertEquals(await say([], true, true), null);
  const other = fake(soon);
  assertEquals(await alarmForLastReminder(other.sb, "u", "فكرني بالبنك الساعة 2", cairo, no, phone(true), true), null);
  assertEquals(other.asked, []);
});

Deno.test("«الغي» alone is asked about, unless it answers a question of Zad", () => {
  assert(bareCancel("الغي", "«زادوفين» مش معاد، هو دوا."));
  assert(!bareCancel("الغي", "تحب أضيفه للقايمة؟"));
  assert(!bareCancel("الغي ميعاد الدكتور", ""));
  assert(!bareCancel("الغي الاشتراك", ""));
});

Deno.test("a medicine is taken, a visit is gone to", () => {
  const home = ["زادوفين", "Sample 10 Tabs"];
  for (const t of ["زادوفين", "تذكير دوا", "دوا الضغط", "حقنة ماما"]) assert(takenNotVisited(t, home), t);
  for (const t of ["دكتور", "جلسة علاج طبيعي", "كشف وتجديد العلاج", "تحليل", "اشتري الدوا", "البنك", "ميعاد زادوفين مع الدكتور"]) assert(!takenNotVisited(t, home), t);
});

Deno.test("a link nobody gave Zad is not sent; one from a tool or the snapshot stays", () => {
  const reply = "دي لينكات:\n- **محل أول**: https://shop-one.example  \n- **محل تاني**: https://shop-two.example";
  const clean = withoutInventedLinks(reply, "عاوز أشتري تمر");
  assert(!clean.includes("http"), clean);
  assertStringIncludes(clean, "محل أول");
  assertStringIncludes(clean, NO_SURE_LINK);
  const real = "شوف: https://real-shop.example/offers/.";
  assertEquals(withoutInventedLinks(real, '{"url":"https://real-shop.example/offers"}'), real);
  const amazon = "https://www.amazon.eg/s?k=tea";
  assertEquals(withoutInventedLinks(amazon, ""), amazon);
  assertEquals(withoutInventedLinks("مفيش لينك.", ""), "مفيش لينك.");
});

Deno.test("a minute away is a countdown, later is the clock's own time", async () => {
  const got: Array<Record<string, string>> = [];
  const sender: AlarmSender = { configured: () => true, send: (_t, d) => { got.push(d); return Promise.resolve("ok"); } };
  const ask = (ms: number) => ringAt(fake([]).sb, "u", "Africa/Cairo", new Date(Date.now() + ms).toISOString(), "الفرن", sender, true);
  assert(await ask(20_000));
  assert(await ask(30 * 60_000));
  assert(!await ask(-1_000));
  assertEquals(got.map((d) => d.action), ["SET_NATIVE_TIMER", "SET_NATIVE_ALARM"]);
  assert(Math.abs(Number(got[0].durationSeconds) - 20) <= 1);
});
