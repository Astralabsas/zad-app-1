import { assertEquals, assert } from "jsr:@std/assert@1";
import {
  capabilities, capabilityLine, EXTERNAL_TOOLS, NOT_SECTIONS, SECTIONS, WRITE_EXCEPTIONS, WRITES_NOT_FLAGGED,
} from "./capabilities.ts";
import { TOOLS } from "./toolDefs.ts";
import { toolsForChannel } from "./capabilities.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import { MUTATING_TOOLS, CHILD_BLOCKED_TOOLS } from "./validators.ts";
import { lastChanceAllowed } from "./receipts.ts";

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

// Sections contract: it is only useful if it cannot drift from the app folders and the tool registry.
const allSectionTools = () =>
  Object.entries(SECTIONS).flatMap(([section, s]) =>
    [...s.reads, ...s.acts, ...s.checks].map((tool) => ({ section, tool }))
  );

Deno.test("sections: every features folder is in exactly one of SECTIONS and NOT_SECTIONS", async () => {
  const dir = new URL("../../../zad_flutter/lib/features/", import.meta.url);
  const folders: string[] = [];
  for await (const e of Deno.readDir(dir)) if (e.isDirectory) folders.push(e.name);
  assert(folders.length > 0, "no feature folders found: the path is wrong");
  for (const f of folders) {
    const inSections = f in SECTIONS, inNot = f in NOT_SECTIONS;
    assert(inSections || inNot, `folder '${f}' is in neither SECTIONS nor NOT_SECTIONS`);
    assert(!(inSections && inNot), `folder '${f}' is in both lists`);
  }
  for (const k of [...Object.keys(SECTIONS), ...Object.keys(NOT_SECTIONS)]) {
    assert(folders.includes(k), `'${k}' is listed but there is no such folder`);
  }
});

Deno.test("sections: every tool named exists, acts write, reads and checks do not", () => {
  const byName = new Map(capabilities().map((c) => [c.name, c]));
  for (const [section, s] of Object.entries(SECTIONS)) {
    for (const t of [...s.reads, ...s.acts, ...s.checks]) assert(byName.has(t), `${section}: tool '${t}' does not exist`);
    for (const t of s.acts) assertEquals(byName.get(t)?.writes, true, `${section}: acts '${t}' must write`);
    for (const t of [...s.reads, ...s.checks]) assertEquals(byName.get(t)?.writes, false, `${section}: '${t}' must not write`);
    for (const t of s.checks) assert(s.reads.includes(t), `${section}: check '${t}' must also be in reads`);
  }
});

Deno.test("sections: acts need a check or a gap that says there is no reader; empty sections need a gap", () => {
  for (const [section, s] of Object.entries(SECTIONS)) {
    if (s.acts.length > 0 && s.checks.length === 0) {
      assert(s.gap?.includes("مفيش أداة"), `${section}: has acts, no checks, and no gap saying there is no tool`);
    }
    if (s.reads.length === 0 && s.acts.length === 0) assert(s.gap, `${section}: no tools at all, so it needs a gap`);
  }
  for (const [k, why] of Object.entries(NOT_SECTIONS)) assert(why.length > 0, `${k}: reason is empty`);
});

Deno.test("sections: every chat tool that writes is in a section or in the exceptions", () => {
  const acted = new Set(Object.values(SECTIONS).flatMap((s) => s.acts));
  const caps = new Map(capabilities().map((c) => [c.name, c]));
  for (const t of CHAT_TOOLS) {
    if (caps.get(t.name)?.writes !== true) continue;
    assert(acted.has(t.name) || t.name in WRITE_EXCEPTIONS, `writing tool '${t.name}' is in no section and not in WRITE_EXCEPTIONS`);
  }
  for (const [t, why] of Object.entries(WRITE_EXCEPTIONS)) {
    assertEquals(caps.get(t)?.writes, true, `exception '${t}' must be a real writing tool`);
    assert(!acted.has(t), `exception '${t}' is also in a section`);
    assert(why.length > 0, `exception '${t}' has no reason`);
  }
});

Deno.test("sections: tools that write but are not flagged stay known, and are not in any acts", () => {
  const caps = new Map(capabilities().map((c) => [c.name, c]));
  const acted = new Set(Object.values(SECTIONS).flatMap((s) => s.acts));
  for (const t of Object.keys(WRITES_NOT_FLAGGED)) {
    // If someone flags it in MUTATING_TOOLS, this fails and the tool must move into a section.
    assertEquals(caps.get(t)?.writes, false, `'${t}' is flagged as writing now: move it into a section`);
    assert(!acted.has(t), `'${t}' cannot be in acts while it is not flagged`);
  }
  assert(allSectionTools().length > 0);
});

Deno.test("writing tools are flagged: the five that were missing", () => {
  for (const t of ["allocate_income", "set_life_goal", "set_item_preference", "open_support_ticket", "weekly_savings_plan"]) {
    assert(MUTATING_TOOLS.includes(t), t);
  }
  // المحاولة الأخيرة الإجبارية ماتفتحش شكوى ولا تعمل خطة محدش طلبها.
  assert(!lastChanceAllowed("open_support_ticket"));
  assert(!lastChanceAllowed("weekly_savings_plan"));
});
