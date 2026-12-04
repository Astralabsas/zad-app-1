import { assertEquals } from "jsr:@std/assert@1";
import { hybridMemoryEnabled, hybridRank } from "./hybridMemoryWiring.ts";

type Note = { id: string; note: string };

function fakeSb(result: { data?: unknown; error?: unknown } | Error) {
  const calls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const sb = {
    rpc(fn: string, args: Record<string, unknown>) {
      calls.push({ fn, args });
      if (result instanceof Error) return Promise.reject(result);
      return Promise.resolve({ data: result.data ?? null, error: result.error ?? null });
    },
  };
  return { sb, calls };
}

const CUR: Note[] = [
  { id: "a", note: "A" },
  { id: "b", note: "B" },
  { id: "c", note: "C" },
  { id: "d", note: "D" },
];

Deno.test("flag parsing: 1/true/on open it, anything else (or missing) keeps it closed", () => {
  const env = (v: string | undefined) => () => v;
  assertEquals(hybridMemoryEnabled(env(undefined)), false);
  assertEquals(hybridMemoryEnabled(env("")), false);
  assertEquals(hybridMemoryEnabled(env("0")), false);
  assertEquals(hybridMemoryEnabled(env("no")), false);
  assertEquals(hybridMemoryEnabled(env("1")), true);
  assertEquals(hybridMemoryEnabled(env(" TRUE ")), true);
  assertEquals(hybridMemoryEnabled(env("on")), true);
  assertEquals(hybridMemoryEnabled((k) => (k === "ZAD_HYBRID_MEMORY" ? "1" : undefined)), true);
});

Deno.test("hits go first in RPC order, the rest keep their old order", async () => {
  const { sb, calls } = fakeSb({ data: [{ id: "c" }, { id: "a" }] });
  const out = await hybridRank(sb, "u1", "قهوة", [0.1, 0.2], CUR);
  assertEquals(out?.map((m) => m.id), ["c", "a", "b", "d"]);
  assertEquals(calls.length, 1);
  assertEquals(calls[0].fn, "zad_memory_hybrid_search");
  assertEquals(calls[0].args, {
    p_user: "u1",
    p_query_text: "قهوة",
    p_query_embedding: [0.1, 0.2],
    p_limit: 12,
  });
});

Deno.test("null embedding is passed through and text-only hits still reorder", async () => {
  const { sb, calls } = fakeSb({ data: [{ id: "b" }] });
  const out = await hybridRank(sb, "u1", "تونة", null, CUR);
  assertEquals(out?.map((m) => m.id), ["b", "a", "c", "d"]);
  assertEquals(calls[0].args.p_query_embedding, null);
});

Deno.test("result is sliced to limit", async () => {
  const { sb } = fakeSb({ data: [{ id: "d" }, { id: "c" }] });
  const out = await hybridRank(sb, "u1", "x", null, CUR, 3);
  assertEquals(out?.map((m) => m.id), ["d", "c", "a"]);
});

Deno.test("notes not in current are ignored", async () => {
  const { sb } = fakeSb({ data: [{ id: "zz" }, { id: "b" }, { id: "yy" }] });
  const out = await hybridRank(sb, "u1", "x", null, CUR);
  assertEquals(out?.map((m) => m.id), ["b", "a", "c", "d"]);
  assertEquals(out?.length, CUR.length);
});

Deno.test("only notes outside current -> null (caller falls back)", async () => {
  const { sb } = fakeSb({ data: [{ id: "zz" }] });
  assertEquals(await hybridRank(sb, "u1", "x", null, CUR), null);
});

Deno.test("rpc error -> null", async () => {
  const { sb } = fakeSb({ error: { message: "boom" } });
  assertEquals(await hybridRank(sb, "u1", "x", null, CUR), null);
});

Deno.test("empty data -> null", async () => {
  const { sb } = fakeSb({ data: [] });
  assertEquals(await hybridRank(sb, "u1", "x", null, CUR), null);
  const { sb: sb2 } = fakeSb({ data: null });
  assertEquals(await hybridRank(sb2, "u1", "x", null, CUR), null);
});

Deno.test("rpc throws -> null", async () => {
  const { sb } = fakeSb(new Error("network down"));
  assertEquals(await hybridRank(sb, "u1", "x", null, CUR), null);
});
