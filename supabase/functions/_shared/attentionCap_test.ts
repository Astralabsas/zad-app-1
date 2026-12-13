import { assertEquals } from "jsr:@std/assert@1";
import { attentionTake } from "./attentionCap.ts";

const fake = (r: { data?: unknown; error?: unknown }, calls: unknown[]) =>
  ({ rpc: (n: string, a: unknown) => { calls.push([n, a]); return Promise.resolve(r); } }) as never;

Deno.test("flag off: allowed and no rpc call", async () => {
  Deno.env.delete("ZAD_ATTENTION_CAP");
  const calls: unknown[] = [];
  assertEquals(await attentionTake(fake({ data: false }, calls), "u", "push"), true);
  assertEquals(calls.length, 0);
});

Deno.test("flag on: refusal, pass, and error fail open", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "1");
  try {
    const calls: unknown[] = [];
    assertEquals(await attentionTake(fake({ data: false }, calls), "u", "push"), false);
    assertEquals(await attentionTake(fake({ data: true }, calls), "u", "push", true), true);
    assertEquals(await attentionTake(fake({ error: new Error("x") }, calls), "u", "push"), true);
    assertEquals(calls.length, 3);
  } finally {
    Deno.env.delete("ZAD_ATTENTION_CAP");
  }
});
