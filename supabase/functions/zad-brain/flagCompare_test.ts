import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import { compareMemory, comparePlans, currentOrder, getArgs, type Note, readOnlyFetch, summarizePlans, summarizeRankings } from "./flagCompare.ts";
import type { Candidate } from "./restockBudget.ts";

Deno.test("only GET and HEAD leave the script", async () => {
  const seen: string[] = [];
  const f = readOnlyFetch((_i, init) => {
    seen.push(init?.method ?? "GET");
    return Promise.resolve(new Response(""));
  });
  await f("http://x/a");
  await f("http://x/a", { method: "HEAD" });
  for (const method of ["POST", "PATCH", "PUT", "DELETE"]) await assertRejects(() => f("http://x/a", { method }), Error, "read-only");
  await assertRejects(() => f(new Request("http://x/a", { method: "POST" })), Error, "read-only");
  assertEquals(seen, ["GET", "HEAD"]);
});

const cand = (name: string, tier: Candidate["tier"], price: number): Candidate => ({ name, tier, daysLeft: 1, price, priceSource: "list" });

Deno.test("plans: both run on the same input, a solver failure never costs money over the budget", async () => {
  const items = [cand("a", "essential", 40), cand("b", "important", 50), cand("c", "luxury", 60)];
  const ok = await comparePlans(items, 100);
  assert(ok.spent[0] <= 100 && ok.spent[1] <= 100);
  assertEquals(ok.essentials, [1, 1]);
  const broken = await comparePlans(items, 100, () => Promise.reject(new Error("no solver")));
  assert(broken.spent[1] <= 100);
  const s = summarizePlans([ok, broken]);
  assertEquals([s.cases, s.fewerEssentials], [2, 0]);
});

const note = (id: string, text: string): Note => ({ id, scope: "self", note: text, confidence: 0.5 });

Deno.test("memory: read RPCs go as GET, and a hit outside the twelve candidates is counted as dropped", async () => {
  const calls: Array<{ fn: string; args: Record<string, unknown>; get: unknown }> = [];
  const sb = {
    rpc: (fn: string, args: Record<string, unknown>, opts?: { get?: boolean }) => {
      calls.push({ fn, args, get: opts?.get });
      const data = fn === "zad_memory_hybrid_search" ? [{ id: "n2" }, { id: "elsewhere" }] : [{ id: "n1" }];
      return Promise.resolve({ data, error: null });
    },
  };
  const { result } = await compareMemory(sb, "u", "coffee", [0.1, 0.2], [note("n1", "likes tea"), note("n2", "coffee at dawn")]);
  assert(calls.every((c) => c.get === true));
  assertEquals(calls.map((c) => c.fn), ["zad_memory_semantic_search", "zad_memory_hybrid_search"]);
  assertEquals(calls[0].args.p_query_embedding, "[0.10000,0.20000]");
  assertEquals(result, { fellBack: false, orderDiffers: true, top3Same: 2, hitsDropped: 1 });
  assertEquals(summarizeRankings([result]).hybridFellBack, 0);
});

Deno.test("memory: a failing hybrid read is reported, not hidden as a fallback only", async () => {
  const errors: string[] = [];
  const sb = { rpc: () => Promise.resolve({ data: null, error: { message: "denied" } }) };
  const { result } = await compareMemory(sb, "u", "x", null, [note("n1", "a")], errors);
  assert(result.fellBack);
  assertEquals(errors, ["zad_memory_hybrid_search: denied"]);
});

Deno.test("null arguments are dropped, and the current order puts semantic hits first", () => {
  assertEquals(getArgs({ a: null, b: 1, c: undefined }), { b: 1 });
  assertEquals(currentOrder([{ id: "1" }, { id: "2" }, { id: "3" }], ["3"]).map((m) => m.id), ["3", "1", "2"]);
});
