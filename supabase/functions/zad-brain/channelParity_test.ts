// م١.٩ تيليجرام فم العقل: التطبيق وتيليجرام بيعدّوا على نفس zad-brain. أي فرق بين القناتين لازم يبقى مقصود
// ومكتوب هنا بسببه، عشان تيليجرام مايبقاش منتج تاني بيرد بشكل مختلف. سطر جديد فيه `source === "telegram"`
// (أو !==) في العقل من غير ما يتضاف هنا = التست يقع.
import { assert, assertEquals } from "jsr:@std/assert@1";

const ALLOWED: Record<string, { count: number; why: string }> = {
  "execCalendarGoals.ts": { count: 6, why: "labels the row's source (telegram/voice/chat); same write, same rules; app_command refuses screens the Telegram bot cannot open" },
  "execHouseholdLookups.ts": { count: 1, why: "the shopping report says how to share a location on this channel" },
  "execStoresPlans.ts": { count: 1, why: "names the channel in the admin message" },
  "index.ts": {
    count: 9,
    why: "the bot attaches the open question itself; app approval cards are parked on the server so one tap claims them once (Telegram keeps its own buttons); who-is-this-medicine buttons on Telegram vs a spoken question in the app; Telegram stores its own turns " +
      "(the app's join the shared conversation); audit source labels; the shopping plan says how to share a location on this channel",
  },
  "memberTraits.ts": { count: 1, why: "personal traits are never said in a Telegram group chat (owner 4/12)" },
  "sharedConversation.ts": { count: 1, why: "the bot records its own button presses; only the app's confirm is written here" },
  "supportHandoff.ts": { count: 1, why: "support reply goes back on the channel it came from" },
};

const BOTH_CHANNEL_RUNNERS = [
  "runDayChange",
  "runFamilyMeeting",
  "runStockAsk",
  "runTravelKit",
  "runFamilyDigest",
  "runAware",
  "runFamilyAware",
  "runAskHappened",
  "runRoutineDelegations",
  "runWeeklyPredictor",
  "runAttentionDigest",
] as const;

function callExpr(src: string, fn: string): string | null {
  const m = new RegExp(`await\\s+${fn}\\(`).exec(src);
  if (!m) return null;
  let depth = 0;
  for (let i = m.index + m[0].length - 1; i < src.length; i++) {
    if (src[i] === "(") depth++;
    else if (src[i] === ")") {
      depth--;
      if (depth === 0) return src.slice(m.index, i + 1);
    }
  }
  return null;
}

Deno.test("every app/Telegram difference in the brain is deliberate and listed", async () => {
  const dir = new URL(".", import.meta.url);
  const found: Record<string, number> = {};
  for await (const e of Deno.readDir(dir)) {
    if (!e.isFile || !e.name.endsWith(".ts") || e.name.endsWith("_test.ts")) continue;
    const text = await Deno.readTextFile(new URL(e.name, dir));
    const n = (text.match(/[sS]ource\s*(===|!==)\s*"telegram"/g) ?? []).length;
    if (n > 0) found[e.name] = n;
  }
  assertEquals(found, Object.fromEntries(Object.entries(ALLOWED).map(([k, v]) => [k, v.count])));
});

Deno.test("proactive runners send to both phone and Telegram via tellPerson", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  for (const fn of BOTH_CHANNEL_RUNNERS) {
    const call = callExpr(src, fn);
    assert(call !== null, `${fn}: call not found in index.ts`);
    assert(!call.includes("pushToDevice("), `${fn}: passed pushToDevice( directly instead of tellPerson`);
    assert(call.includes("tellPerson("), `${fn}: must use tellPerson so Telegram receives the message too`);
  }
});
