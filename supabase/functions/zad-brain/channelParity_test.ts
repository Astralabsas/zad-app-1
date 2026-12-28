// م١.٩ تيليجرام فم العقل: التطبيق وتيليجرام بيعدّوا على نفس zad-brain. أي فرق بين القناتين لازم يبقى مقصود
// ومكتوب هنا بسببه، عشان تيليجرام مايبقاش منتج تاني بيرد بشكل مختلف. سطر جديد فيه `source === "telegram"`
// (أو !==) في العقل من غير ما يتضاف هنا = التست يقع.
import { assertEquals } from "jsr:@std/assert@1";

const ALLOWED: Record<string, { count: number; why: string }> = {
  "execCalendarGoals.ts": { count: 5, why: "labels the row's source (telegram/voice/chat); same write, same rules" },
  "execStoresPlans.ts": { count: 1, why: "names the channel in the admin message" },
  "index.ts": {
    count: 8,
    why: "the bot attaches the open question itself; who-is-this-medicine buttons on Telegram vs a spoken question in the app; Telegram stores its own turns " +
      "(the app's join the shared conversation); audit source labels; the shopping plan says how to share a location on this channel",
  },
  "memberTraits.ts": { count: 1, why: "personal traits are never said in a Telegram group chat (owner 4/12)" },
  "sharedConversation.ts": { count: 1, why: "the bot records its own button presses; only the app's confirm is written here" },
  "supportHandoff.ts": { count: 1, why: "support reply goes back on the channel it came from" },
};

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
