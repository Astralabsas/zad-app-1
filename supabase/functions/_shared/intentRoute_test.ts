import { assert, assertEquals } from "jsr:@std/assert@1";
import { INTENTS, parseIntents, routerPrompt, toolsFor } from "./intentRoute.ts";

Deno.test("routerPrompt: contains every intent", () => {
  const prompt = routerPrompt("hello world");
  for (const intent of INTENTS) {
    assert(prompt.includes(intent), `Prompt missing intent: ${intent}`);
  }
  assert(prompt.includes("Reply ONLY with a JSON array of at most 3 intents from the list."));
});

Deno.test("routerPrompt: cuts message to 500 characters", () => {
  const longMsg = "a".repeat(600);
  const prompt = routerPrompt(longMsg);
  const expectedCut = "a".repeat(500);
  assert(prompt.includes(expectedCut));
  assert(!prompt.includes("a".repeat(501)));
});

Deno.test("parseIntents: parses plain array", () => {
  const parsed = parseIntents('["buy", "money"]');
  assertEquals(parsed, ["buy", "money"]);
});

Deno.test("parseIntents: parses array inside text/code fence", () => {
  const reply = "Here are the intents:\n```json\n[\"travel\", \"health\"]\n```\nHope this helps!";
  assertEquals(parseIntents(reply), ["travel", "health"]);
});

Deno.test("parseIntents: unknown and duplicate intents dropped, trims and lowercases", () => {
  const reply = '["BUY", "unknown_intent", " buy ", "worry", 123, null]';
  assertEquals(parseIntents(reply), ["buy", "worry"]);
});

Deno.test("parseIntents: limits to max 3 intents", () => {
  const reply = '["buy", "travel", "health", "money", "worry"]';
  assertEquals(parseIntents(reply), ["buy", "travel", "health"]);
});

Deno.test("parseIntents: none handling (dropped if other intents exist, kept if alone)", () => {
  assertEquals(parseIntents('["none"]'), ["none"]);
  assertEquals(parseIntents('["none", "none"]'), ["none"]);
  assertEquals(parseIntents('["none", "clash"]'), ["clash"]);
  assertEquals(parseIntents('["buy", "none", "travel"]'), ["buy", "travel"]);
});

Deno.test("parseIntents: bad JSON returns empty array", () => {
  assertEquals(parseIntents("no json here"), []);
  assertEquals(parseIntents("[not valid json]"), []);
  assertEquals(parseIntents('{"buy": true}'), []);
  assertEquals(parseIntents(""), []);
});

Deno.test("toolsFor: maps intents correctly and dedupes preserving order", () => {
  assertEquals(toolsFor(["buy"]), ["buy_talk"]);
  assertEquals(toolsFor(["clash"]), ["priority_plan"]);
  assertEquals(toolsFor(["month_end"]), ["month_end"]);
  assertEquals(toolsFor(["money"]), ["month_end"]);
  assertEquals(toolsFor(["why_not_told"]), ["quiet_reason"]);
  assertEquals(toolsFor(["web"]), ["web_search"]);
  assertEquals(toolsFor(["travel", "health", "worry", "tired", "family", "stock", "none"]), []);
  // Deduplication check: money and month_end both map to month_end
  assertEquals(toolsFor(["money", "month_end", "buy"]), ["month_end", "buy_talk"]);
});
