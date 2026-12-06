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
  assertStringIncludes(src, "loadMemberTraitsBlock(sb, userId, snap?.family, body.source)");
  assertStringIncludes(src, "member_traits: await memberTraitsEarly,");
});

// قرار المالك ٤/١٢: ولا سمة في جروب.
function bound(chats: number[], error: unknown = null) {
  const calls: unknown[][] = [];
  const query = {
    select: () => query,
    eq: () => query,
    not: () => query,
    limit: () => Promise.resolve({ data: chats.map((chat_id) => ({ chat_id })), error }),
  };
  const sb = {
    from: () => query,
    rpc: (...a: unknown[]) => (calls.push(a), Promise.resolve({ data: [{ name: "كريم", facts: [{ text: "الكورة" }] }], error: null })),
    // deno-lint-ignore no-explicit-any
  } as any;
  return { sb, calls };
}

Deno.test("member traits: telegram hears them in a private chat only", async () => {
  const own = bound([555]);
  assertStringIncludes(await loadMemberTraitsBlock(own.sb, "u1", {}, "telegram"), "كريم");
  for (const closed of [bound([-100123]), bound([]), bound([555], { message: "x" })]) {
    assertEquals(await loadMemberTraitsBlock(closed.sb, "u1", {}, "telegram"), "");
    assertEquals(closed.calls.length, 0);
  }
});

Deno.test("member traits: one capped context line, only for the asker, and never an unsure number", () => {
  const rhythm = (pair: string, higher: string, gap_pct: number) => ({ kind: "context_rhythm", data: { pair, higher, gap_pct } });
  const me = memberTraitsBlock([{
    is_me: true,
    traits: [rhythm("weekend", "weekend", 45), rhythm("rain", "rainy", 60), { kind: "interest", data: { name: "مطعم" } }],
  }]);
  assertStringIncludes(me, "بيصرف في الويك إند أكتر من باقي الأسبوع بحوالي 45٪");
  assertEquals(me.includes("الأيام الممطرة"), false, "one line, not two");
  assertStringIncludes(me, "بيتردد على مطعم");
  // فرد تاني: ولا سطر، حتى لو السيرفر بعته.
  assertEquals(memberTraitsBlock([{ is_me: false, name: "كريم", traits: [rhythm("weekend", "weekend", 45)] }]), "");
  // رقم مش مفهوم = ولا سطر.
  assertEquals(memberTraitsBlock([{ is_me: true, traits: [rhythm("rain", "dry", 5), rhythm("x", "y", Number.NaN)] }]), "");
});
