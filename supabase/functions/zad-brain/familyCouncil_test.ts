import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { executeTool } from "./index.ts";
import { freshContext, MUTATING_TOOLS, validateFamilyCouncil } from "./validators.ts";

const DAD = "11111111-1111-4111-8111-111111111111";
const SCOPE = { source: "app_chat", runId: "council-run-1" } as const;

function fakeDb(reply: unknown, error: { message: string } | null = null) {
  const calls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const inserts: Array<{ table: string; row: Record<string, unknown> }> = [];
  const sb = {
    rpc: (fn: string, args: Record<string, unknown>) => (calls.push({ fn, args }), Promise.resolve({ data: reply, error })),
    from: (table: string) => ({
      insert: (row: Record<string, unknown>) => (inserts.push({ table, row }), Promise.resolve({ error: null })),
    }),
  };
  return { sb: sb as any, calls, inserts };
}
const run = (sb: any, input: unknown, ctx = freshContext(DAD)) => executeTool(sb, DAD, "family_council", input as any, {}, ctx, SCOPE);

Deno.test("family_council: the caller is always the signed-in customer and caller-made weights go nowhere", async () => {
  const { sb, calls, inserts } = fakeDb({ ok: true, option: "ادخار", voters: 2 });
  const ctx = freshContext(DAD);
  await run(sb, { action: "resolve", session_id: "s1", p_uid: "someone-else", weights: { [DAD]: 10 } }, ctx);
  assertEquals(calls, [{ fn: "zad_council_resolve_as", args: { p_uid: DAD, p_session: "s1" } }]);
  assertEquals(ctx.mutationCount, 1);
  assertEquals(inserts[0].table, "agent_actions");
  assertEquals(inserts[0].row.target_table, null);
});

Deno.test("family_council: open and vote pass the customer's words to the door", async () => {
  const { sb, calls } = fakeDb({ ok: true });
  await run(sb, { action: "open", topic: "المصيف", options: ["مطروح", "الساحل"], closes_in_hours: 24 });
  await run(sb, { action: "vote", session_id: "s1", option: "مطروح", veto: true });
  assertEquals(calls[0].args, { p_uid: DAD, p_topic: "المصيف", p_domain: "general", p_options: ["مطروح", "الساحل"], p_hours: 24 });
  assertEquals(calls[1].args, { p_uid: DAD, p_session: "s1", p_option: "مطروح", p_score: null, p_veto: true });
});

Deno.test("family_council: a refusal is said plainly and records nothing", async () => {
  for (
    const [reply, says] of [
      [{ ok: false, reason: "need_votes", have: 1, need: 2 }, "المطلوب 2"],
      [{ ok: false, reason: "tie" }, "تعادل"],
      [{ ok: false, reason: "something_new" }, "ماتنفذش"],
      [null, "ماردّش"],
    ] as const
  ) {
    const { sb, inserts } = fakeDb(reply);
    const ctx = freshContext(DAD);
    const out = await run(sb, { action: "resolve", session_id: "s1" }, ctx);
    assertStringIncludes(out, "مرفوض");
    assertStringIncludes(out, says);
    assertEquals([inserts.length, ctx.mutationCount], [0, 0]);
  }
});

Deno.test("family_council: list is a read", async () => {
  const { sb, calls, inserts } = fakeDb({ enabled: false, sessions: [{ id: "s1", topic: "المصيف" }] });
  const ctx = freshContext(DAD);
  assertStringIncludes(await run(sb, { action: "list" }, ctx), "المصيف");
  assertEquals(calls[0].fn, "zad_council_state_as");
  assertEquals([inserts.length, ctx.mutationCount], [0, 0]);
});

Deno.test("family_council validator: action, topic, options, score and rate", async () => {
  assert(MUTATING_TOOLS.includes("family_council"));
  const ok = async (input: unknown) => (await validateFamilyCouncil(input, {}, freshContext(DAD))).ok;
  assertEquals(await ok({ action: "list" }), true);
  assertEquals(await ok({ action: "open", topic: "خطة المصيف", options: ["الساحل", "مطروح"] }), true);
  assertEquals(await ok({ action: "open", topic: "خ", options: ["أ", "ب"] }), false);
  assertEquals(await ok({ action: "open", topic: "خطة", options: ["واحد"] }), false);
  assertEquals(await ok({ action: "vote", session_id: "s1", option: "أ", score: 0.5 }), true);
  assertEquals(await ok({ action: "vote", session_id: "s1", option: "أ" }), false);
  assertEquals(await ok({ action: "vote", session_id: "s1", option: "أ", veto: true }), true);
  assertEquals(await ok({ action: "vote", session_id: "s1", option: "أ", score: 1.5 }), false);
  assertEquals(await ok({ action: "resolve" }), false);
  assertEquals(await ok({ action: "rate", session_id: "s1" }), false);
  assertEquals(await ok({ action: "rate", session_id: "s1", worked: false }), true);
});
