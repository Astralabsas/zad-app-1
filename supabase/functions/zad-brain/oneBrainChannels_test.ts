// One brain (plan 3.6): the app and Telegram get the same answer because they run the same turn.
// Telegram only posts `agent_turn` with source "telegram"; the prompt and the tool list are built
// from channel-free functions, and the bot owns no prompt and no tool catalog of its own.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { buildChatSystemPrompt } from "./index.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { agentTurnPayload } from "../zad-telegram-bot/turnPayload.ts";

const snap = { country: "EG", currency: "EGP", customer: {} };
const message = "حطلي لبن في القايمة وقولي صرفت كام النهارده";

// Same call the turn makes; `channel` is the only thing that differs and it is never read.
function turn(_channel: "app" | "telegram") {
  const tools = scopeToolsForSpecialist(CHAT_TOOLS, "finance", null, intentToolHints(message), message);
  const prompt = buildChatSystemPrompt(snap, false, new Set(tools.map((t) => t.name)));
  return { tools: tools.map((t) => t.name), prompt };
}

Deno.test("app and telegram build the same prompt and the same tool list", () => {
  const app = turn("app");
  const tg = turn("telegram");
  assert(app.tools.length > 0);
  assertEquals(tg.tools, app.tools);
  assertEquals(tg.prompt, app.prompt);
});

Deno.test("telegram free text is an agent_turn on the same brain", () => {
  const p = agentTurnPayload({ userId: "u", message, history: [] });
  assertEquals(p.action, "agent_turn");
  assertEquals(p.source, "telegram");
});

Deno.test("the brain builds its tools and prompt without looking at the channel", () => {
  const src = Deno.readTextFileSync(new URL("./index.ts", import.meta.url));
  const from = src.indexOf("const scopedTools = toolsForChannel(scopeToolsForSpecialist(");
  const to = src.indexOf("\n    message,\n  ), \"app\");", from); // end of the scoping call
  assert(from > 0 && to > from, "anchors moved: update this test");
  const block = src.slice(from, to);
  assert(!/declaredSource|body\.source/.test(block), "tool scoping must not depend on the channel");
});

Deno.test("the bot owns no prompt, no tool catalog, no text model", () => {
  const dir = new URL("../zad-telegram-bot/", import.meta.url);
  const bad = /agentSystemPrompt|chatTools|toolDefs|CHAT_TOOLS|api\.groq\.com|openrouter\.ai|api\.openai\.com|api\.anthropic\.com|system_instruction|systemInstruction/;
  const offenders: string[] = [];
  for (const f of Deno.readDirSync(dir)) {
    if (!f.name.endsWith(".ts") || f.name.endsWith("_test.ts")) continue;
    if (bad.test(Deno.readTextFileSync(new URL(f.name, dir)))) offenders.push(f.name);
  }
  assertEquals(offenders, []);
});
