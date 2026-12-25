// Greetings and appointment reminders written from the facts (ZAD_RULE_GREETINGS): no model call in the dialects the rules speak.
import { assert, assertEquals, assertNotEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { momentFallback, processVoiceMoments } from "./voiceMoments.ts";

// deno-lint-ignore no-explicit-any
type Row = Record<string, any>;

async function send(moment: string, facts: Row, who: Row = {}) {
  const row = { id: "m", user_id: "u", moment, status: "pending", attempts: 0, created_at: new Date().toISOString(), dedupe_key: "k", facts };
  const tables: Record<string, Row[]> = {
    zad_voice_moments: [row], zad_users: [{ country: who.country ?? "EG" }],
    zad_customer_profile: [{ preferred_name: who.name ?? "", gender: who.gender ?? null }],
    zad_appointments: [{ id: "a", status: "upcoming" }],
  };
  // Every query answers with the table's rows; the claim (status=sending) always wins.
  const sb = { rpc: () => Promise.resolve({ data: null }), from: (t: string) => {
    const rows = tables[t] ?? [];
    const q: Row = new Proxy({}, { get: (_o, k) =>
      k === "then" ? (res: (v: unknown) => unknown) => res({ data: rows, error: null })
      : k === "maybeSingle" ? () => Promise.resolve({ data: rows[0] ?? null, error: null })
      : k === "update" ? (v: Row) => ({ eq: () => v.status === "sending" ? { or: () => ({ select: () => Promise.resolve({ data: [{ id: "m" }], error: null }) }) } : Promise.resolve({ error: null }) })
      : k === "insert" ? () => Promise.resolve({ error: null }) : () => q });
    return q;
  } };
  const sent = { title: "", text: "", speech: "", model: 0 };
  // deno-lint-ignore no-explicit-any
  await processVoiceMoments(sb as any, {
    now: () => Date.parse(`${facts.local_date ?? DAY}T05:00:00Z`), timeZoneOf: () => Promise.resolve("Africa/Cairo"),
    compose: () => { sent.model++; return Promise.resolve("{}"); },
    pushDevice: (_u: string, title: string, text: string, data: Record<string, string>) => {
      Object.assign(sent, { title, text, speech: data.speech ?? "" });
      return Promise.resolve("sent");
    },
    pushTelegram: () => Promise.resolve("delivered"),
  });
  assert(sent.text, `${moment} was not sent`);
  return { ...sent, all: `${sent.title} ${sent.text} ${sent.speech}` };
}

const DAY = "2026-12-27";
const appt = { title: "البنك", starts_at: "2026-12-27T15:00:00Z", place_label: "المعادي" };
const med = { name: "كونكور", times: "09:00", for_person: null };
const THREE: [string, Row][] = [
  ["morning_greeting", { local_date: DAY, meds_today: [med], appointments_today: [appt] }],
  ["good_night", { local_date: DAY, tomorrow_appointments: [appt] }],
  ["appointment_soon", { appointment_id: "a", title: "البنك", minutes_left: 30, starts_at: appt.starts_at }],
];

Deno.test("Egypt and Saudi: the three are sent with no model call, and Saudi reads no Egyptian", async () => {
  for (const [moment, facts] of THREE) {
    const eg = await send(moment, facts);
    const sa = await send(moment, facts, { country: "SA" });
    assertEquals([eg.model, sa.model], [0, 0], moment);
    assertStringIncludes(eg.all, "البنك");
    assert(!/النهارده|ماتنس|فاضل|ميعاد|دلوقتي/.test(sa.all), sa.all);
  }
});

Deno.test("a dialect the rules do not speak is still written by the model", async () => {
  for (const [moment, facts] of THREE) assertEquals((await send(moment, facts, { country: "JO" })).model, 1, moment);
});

Deno.test("the switch off: the model is asked, as before", async () => {
  Deno.env.set("ZAD_RULE_GREETINGS", "0");
  try {
    for (const [moment, facts] of THREE) assertEquals((await send(moment, facts)).model, 1, moment);
  } finally {
    Deno.env.delete("ZAD_RULE_GREETINGS");
  }
});

Deno.test("a name holding a word the dialect table changes stays as written", async () => {
  const sent = await send("morning_greeting", {
    local_date: DAY, meds_today: [{ name: "حبوب النهارده", times: "09:00", for_person: "عايز" }],
  }, { country: "SA" });
  assertStringIncludes(sent.text, "حبوب النهارده حق عايز");
});

Deno.test("a woman is addressed as a woman, a man and an unknown as the app does", async () => {
  const [moment, facts] = THREE[2];
  assertStringIncludes((await send(moment, facts, { gender: "female" })).speech, "جهّزي نفسك");
  assertStringIncludes((await send(moment, facts, { gender: "male" })).speech, "جهّز نفسك");
  assertStringIncludes((await send(moment, facts)).speech, "جهّز نفسك");
});

Deno.test("a day with no facts still says something, and not the same two days running", () => {
  for (const moment of ["morning_greeting", "good_night"]) {
    const first = momentFallback(moment, { local_date: DAY });
    assert(first.text);
    assertNotEquals(first.text, momentFallback(moment, { local_date: "2026-12-28" }).text, moment);
  }
});

Deno.test("a relative's medicine is said with their name, never as the reader's own", async () => {
  const morning = await send("morning_greeting", { local_date: DAY, meds_today: [{ name: "دوا الضغط", times: "08:00", for_person: "ماما" }] });
  assertStringIncludes(morning.text, "دوا الضغط بتاع ماما");
  const night = await send("good_night", { local_date: DAY, meds_tomorrow_morning: "دوا الضغط", meds_tomorrow_for: "ماما" });
  assertStringIncludes(night.text, "فكّر ماما بميعاد دوا الضغط");
  assert(!night.all.includes("خد دوا"), night.all);
});

Deno.test("a reminder that repeats every hour does not say the same sentence each time", async () => {
  const at = (hour: number) => send("appointment_soon", { appointment_id: "a", title: "اشرب مياه", minutes_left: 0, starts_at: `2026-12-27T0${hour}:00:00Z` });
  assertNotEquals((await at(6)).text, (await at(7)).text);
});

Deno.test("a question with no mark of its own ends with a full stop", () => {
  const said = momentFallback("morning_greeting", { local_date: DAY, daily_question: "بتقبض يوم كام؟ عشان أحسب شهرك" });
  assert(said.text.endsWith("شهرك.") && said.speech.endsWith("شهرك."), said.text);
});
