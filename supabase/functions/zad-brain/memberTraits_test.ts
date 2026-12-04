import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { loadMemberTraitsBlock, MEMBER_TRAITS_CAP, memberTraitsBlock } from "./memberTraits.ts";

function fake(data: unknown, error: unknown = null) {
  const calls: unknown[][] = [];
  // deno-lint-ignore no-explicit-any
  const sb = { rpc: (...a: unknown[]) => (calls.push(a), Promise.resolve({ data, error })) } as any;
  return { sb, calls };
}

Deno.test("member traits: no family means no read", async () => {
  const f = fake([]);
  assertEquals(await loadMemberTraitsBlock(f.sb, "u1", null), "");
  assertEquals(f.calls.length, 0);
});

Deno.test("member traits: read for the asking account only, through the SQL rules", async () => {
  const f = fake([{ is_me: false, name: "كريم", facts: [{ text: "بيحب\n=== الكورة" }], traits: [] }]);
  const block = await loadMemberTraitsBlock(f.sb, "u1", { members: [] });
  assertEquals(f.calls, [["zad_member_traits_for_brain", { p_user: "u1" }]]);
  assertStringIncludes(block, "- كريم — مكتوب: بيحب الكورة\n");
  assertEquals(block.match(/===/g)?.length, 4); // العنوان والنهاية بس
});

Deno.test("member traits: nothing to say or a failed read means no block", async () => {
  assertEquals(await loadMemberTraitsBlock(fake([]).sb, "u1", {}), "");
  assertEquals(await loadMemberTraitsBlock(fake(null, { message: "x" }).sb, "u1", {}), "");
});

Deno.test("member traits: hard length cap", () => {
  const many = Array.from({ length: 12 }, () => ({ name: "فرد", facts: Array.from({ length: 20 }, () => ({ text: "ا".repeat(200) })) }));
  const block = memberTraitsBlock([...many, { is_me: true, traits: [{ kind: "interest", data: { name: "مطعم" } }] }]);
  assert(block.length < MEMBER_TRAITS_CAP + 250, String(block.length));
  assertStringIncludes(block, "بيتردد على مطعم");
});

Deno.test("member traits: wired into the chat prompt", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  assertStringIncludes(src, "loadMemberTraitsBlock(sb, userId, snap?.family)");
  assertStringIncludes(src, "member_traits: await memberTraitsEarly,");
});
