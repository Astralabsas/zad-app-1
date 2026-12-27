import {
  assert,
  assertEquals,
} from "jsr:@std/assert@1";
import {
  INTENTS,
  routerPrompt,
  parseIntents,
  toolsFor,
} from "./intentRoute.ts";
import type { Intent } from "./intentRoute.ts";

Deno.test("routerPrompt includes all intents and truncated message", () => {
  const longMsg = "A".repeat(500) + "B".repeat(100);
  const prompt = routerPrompt(longMsg);
  for (const i of INTENTS) {
    assert(prompt.toLowerCase().includes(i));
  }
  assertEquals(prompt.includes("A".repeat(500)), true);
  assertEquals(prompt.includes("B"), false); // cut to 500 chars
});

Deno.test("parseIntents plain array", () => {
  const reply = `[ "buy", "travel", "none" ]`;
  const intents = parseIntents(reply);
  assertEquals(intents, ["buy", "travel"]);
});

Deno.test("parseIntents with code fence", () => {
  const reply = "Here you go:\n```json\n[\"money\",\"web\",\"unknown\"]\n```";
  const intents = parseIntents(reply);
  assertEquals(intents, ["money", "web"]);
});

Deno.test("parseIntents unknown and duplicate intents", () => {
  const reply = `["buy","buy","clash","unknown","none"]`;
  const intents = parseIntents(reply);
  assertEquals(intents, ["buy", "clash"]);
});

Deno.test("parseIntents max three", () => {
  const reply = `["buy","travel","health","web"]`;
  const intents = parseIntents(reply);
  assertEquals(intents.length, 3);
  assertEquals(intents, ["buy", "travel", "health"]);
});

Deno.test("parseIntents none handling", () => {
  const onlyNone = `["none"]`;
  assertEquals(parseIntents(onlyNone), ["none"]);

  const withNone = `["buy","none"]`;
  assertEquals(parseIntents(withNone), ["buy"]);
});

Deno.test("parseIntents bad JSON returns empty", () => {
  const reply = `[buy, travel]`;
  assertEquals(parseIntents(reply), []);
});

Deno.test("toolsFor mapping and dedupe", () => {
  const intents: Intent[] = ["buy", "money", "month_end", "web", "buy"];
  const tools = toolsFor(intents);
  assertEquals(tools, ["buy_talk", "month_end", "web_search"]);
});
