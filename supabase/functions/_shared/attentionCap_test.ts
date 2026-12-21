import { assertEquals } from "jsr:@std/assert@1";
import { attentionTake } from "./attentionCap.ts";

const fake = (r: { data?: unknown; error?: unknown }, calls: unknown[]) =>
  ({ rpc: (n: string, a: unknown) => { calls.push([n, a]); return Promise.resolve(r); } }) as never;

Deno.test("flag off: allowed and no rpc call", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "0");
  try {
    const calls: unknown[] = [];
    assertEquals(await attentionTake(fake({ data: false }, calls), "u", "push"), true);
    assertEquals(calls.length, 0);
  } finally {
    Deno.env.delete("ZAD_ATTENTION_CAP");
  }
});

Deno.test("flag on: refusal, pass, and error fail open", async () => {
  Deno.env.delete("ZAD_ATTENTION_CAP");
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

Deno.test("flag explicitly on (1): refusal returns false", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "1");
  try {
    const calls: unknown[] = [];
    assertEquals(await attentionTake(fake({ data: false }, calls), "u", "push"), false);
    assertEquals(calls.length, 1);
  } finally {
    Deno.env.delete("ZAD_ATTENTION_CAP");
  }
});

import { attentionUnseenRatio } from "./attentionCap.ts";

Deno.test("unseen ratio over insights and notifications", async () => {
  const rows: Record<string, unknown[]> = {
    zad_insights: [{ seen_at: "x" }, { seen_at: null }],
    app_notifications: [{ is_read: true }, { is_read: true }, { is_read: false }, { is_read: true }],
  };
  const q = (t: string) => ({ select: () => ({ gte: () => ({ lt: () => Promise.resolve({ data: rows[t] }) }) }) });
  const r = await attentionUnseenRatio({ from: q } as never, "2026-12-13");
  assertEquals(r, { shown: 6, unseen: 2, ratio: 2 / 6 });
  rows.zad_insights = []; rows.app_notifications = [];
  assertEquals((await attentionUnseenRatio({ from: q } as never, "2026-12-13")).ratio, null);
});
