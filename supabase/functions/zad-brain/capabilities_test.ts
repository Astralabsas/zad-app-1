import { assertEquals, assert } from "jsr:@std/assert@1";
import { capabilities, capabilityLine, EXTERNAL_TOOLS } from "./capabilities.ts";
import { TOOLS } from "./toolDefs.ts";
import { toolsForChannel } from "./capabilities.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import { MUTATING_TOOLS, CHILD_BLOCKED_TOOLS } from "./validators.ts";

Deno.test("capabilities: length equals CHAT_TOOLS.length and names are unique", () => {
  const caps = capabilities();
  const chatNames = CHAT_TOOLS.map((t) => t.name);
  // Every chat tool and every toolDefs tool has exactly one registry entry, and nothing else does.
  const expected = new Set([...chatNames, ...TOOLS.map((t) => t.name)]);
  assertEquals(new Set(caps.map((c) => c.name)), expected);
  assertEquals(caps.length, expected.size);

  const names = caps.map((c) => c.name);
  const uniqueNames = new Set(names);
  assertEquals(names.length, uniqueNames.size, "Tool names in registry must be unique");
});

Deno.test("capabilities: every 'when' is non-empty and ≤160 chars", () => {
  const caps = capabilities();
  for (const cap of caps) {
    assert(cap.when.length > 0, `Capability '${cap.name}' has an empty 'when' field`);
    assert(
      cap.when.length <= 160,
      `Capability '${cap.name}' has a 'when' field longer than 160 chars (${cap.when.length})`,
    );
  }
});

Deno.test("capabilities: writes logic matches MUTATING_TOOLS", () => {
  const caps = capabilities();

  // 1. Check a tool that is known to be mutating
  const mutatingName = MUTATING_TOOLS.find((n) => CHAT_TOOLS.some((t) => t.name === n));
  if (mutatingName) {
    const cap = caps.find((c) => c.name === mutatingName);
    assertEquals(cap?.writes, true, `Tool '${mutatingName}' should have writes=true`);
  }

  // 2. Check the first tool in CHAT_TOOLS that is NOT in MUTATING_TOOLS
  const nonMutatingName = CHAT_TOOLS.find((t) => !MUTATING_TOOLS.includes(t.name))?.name;
  if (nonMutatingName) {
    const cap = caps.find((c) => c.name === nonMutatingName);
    assertEquals(cap?.writes, false, `Tool '${nonMutatingName}' should have writes=false`);
  }
});

Deno.test("capabilities: childAllowed logic matches CHILD_BLOCKED_TOOLS", () => {
  const caps = capabilities();

  // Check a tool that is known to be blocked for children
  const blockedName = CHILD_BLOCKED_TOOLS.find((n) => CHAT_TOOLS.some((t) => t.name === n));
  if (blockedName) {
    const cap = caps.find((c) => c.name === blockedName);
    assertEquals(cap?.childAllowed, false, `Tool '${blockedName}' should have childAllowed=false`);
  }
});

Deno.test("capabilityLine: formats correctly", () => {
  const cap = {
    name: "x",
    when: "y",
    writes: true,
    childAllowed: false,
    where: ["app"] as const,
    cost: "free" as const,
  };
  assertEquals(capabilityLine(cap), "x: y [كتابة، مش للأطفال]");
});

Deno.test("toolsForChannel: telegram keeps chat tools, cron keeps background tools", () => {
  const tg = toolsForChannel(CHAT_TOOLS, "telegram").map((t) => t.name);
  assertEquals(tg.length, CHAT_TOOLS.length);
  assert(tg.includes("remember"));
  assert(toolsForChannel(TOOLS, "cron").some((t) => t.name === "emit_insight"));
  assertEquals(toolsForChannel(CHAT_TOOLS, "app").length, CHAT_TOOLS.length);
});

Deno.test("capabilities: cost is external only for listed tools, and every listed tool exists", () => {
  const caps = capabilities();
  for (const n of EXTERNAL_TOOLS) assertEquals(caps.find((c) => c.name === n)?.cost, "external", n);
  assertEquals(caps.filter((c) => c.cost === "external").length, EXTERNAL_TOOLS.length);
});
