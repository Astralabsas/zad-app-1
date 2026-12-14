import { assertEquals } from "jsr:@std/assert@1";
import { recordUsage } from "./usageLedger.ts";

Deno.test("recordUsage sends the row shape to zad_usage_record", async () => {
  let got: { fn: string; args: Record<string, unknown> } | null = null;
  const sb = { rpc: (fn: string, args: Record<string, unknown>) => { got = { fn, args }; return Promise.resolve({ error: null }); } };
  recordUsage(sb as never, { userId: "u1", source: "zad-brain", kind: "model", model: "m", inputTokens: 5, outputTokens: 7 });
  await new Promise((r) => setTimeout(r, 0));
  assertEquals(got!.fn, "zad_usage_record");
  assertEquals(got!.args.p_user, "u1");
  assertEquals([got!.args.p_input_tokens, got!.args.p_output_tokens, got!.args.p_request_key], [5, 7, null]);
});

Deno.test("recordUsage never throws when the insert errors, rejects or throws", async () => {
  recordUsage({ rpc: () => Promise.resolve({ error: { message: "boom" } }) } as never, { userId: "u", source: "s", kind: "model" });
  recordUsage({ rpc: () => Promise.reject(new Error("net")) } as never, { userId: "u", source: "s", kind: "model" });
  recordUsage({ rpc: () => { throw new Error("sync"); } } as never, { userId: "u", source: "s", kind: "model" });
  await new Promise((r) => setTimeout(r, 0));
});
