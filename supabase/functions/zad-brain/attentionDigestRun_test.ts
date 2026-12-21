import { assert, assertEquals } from "jsr:@std/assert@1";
import { attentionMeta, attentionTake } from "../_shared/attentionCap.ts";
import { runAttentionDigest } from "./attentionDigestRun.ts";

const NOON_UTC = Date.parse("2026-12-14T18:30:00Z"); // 20:30 in Cairo (UTC+2)

function fakeSb(opts: { claim: { title: string; topic: string | null }[][]; tz?: string }) {
  let claims = 0;
  const calls: string[] = [];
  const q = (rows: unknown[]) => {
    const b: Record<string, unknown> = {};
    for (const k of ["select", "eq", "gte", "limit", "in"]) b[k] = () => b;
    b.then = (r: (v: unknown) => void) => r({ data: rows });
    return b;
  };
  const sb = {
    from: (t: string) => q(t === "zad_attention_sends" ? [{ user_id: "u1" }, { user_id: "u1" }] : [{ id: "u1", timezone: opts.tz ?? "Africa/Cairo" }]),
    rpc: (fn: string) => { calls.push(fn); return Promise.resolve({ data: fn === "zad_attention_digest_claim" ? (opts.claim[claims++] ?? []) : null, error: null }); },
  };
  return { sb: sb as never, calls };
}

Deno.test("flag off: nothing happens", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "0");
  const { sb, calls } = fakeSb({ claim: [] });
  assertEquals(await runAttentionDigest(sb, () => Promise.resolve(), NOON_UTC), { checked: 0, sent: 0, skipped: 0 });
  assertEquals(calls.length, 0);
});

Deno.test("sends one line from 20:00, then nothing on the second tick (claim returns empty)", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "1");
  try {
    const sent: string[] = [];
    const { sb } = fakeSb({ claim: [[{ title: "عرض على الأرز", topic: "عروض" }, { title: "نصيحة", topic: null }], []] });
    const send = (_u: string, _t: string, b: string) => { sent.push(b); return Promise.resolve(); };
    assertEquals((await runAttentionDigest(sb, send, NOON_UTC)).sent, 1);
    assertEquals(sent[0], "فاتك النهارده: عروض، نصيحة");
    assertEquals((await runAttentionDigest(sb, send, NOON_UTC)).sent, 0);
    assertEquals(sent.length, 1);
  } finally { Deno.env.delete("ZAD_ATTENTION_CAP"); }
});

Deno.test("before 20:00 local: no claim, no send", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "1");
  try {
    const { sb, calls } = fakeSb({ claim: [[{ title: "x", topic: null }]] });
    const r = await runAttentionDigest(sb, () => Promise.reject(new Error("no")), Date.parse("2026-12-14T12:00:00Z"));
    assertEquals(r.sent, 0);
    assert(!calls.includes("zad_attention_digest_claim"));
  } finally { Deno.env.delete("ZAD_ATTENTION_CAP"); }
});

Deno.test("attentionTake passes priority, title and topic to the gate; flag off makes no call", async () => {
  Deno.env.set("ZAD_ATTENTION_CAP", "0");
  const args: Record<string, unknown>[] = [];
  const sb = { rpc: (_f: string, a: Record<string, unknown>) => { args.push(a); return Promise.resolve({ data: false, error: null }); } } as never;
  assertEquals(await attentionTake(sb, "u", "push", false, { priority: "low", title: "t" }), true);
  assertEquals(args.length, 0);
  Deno.env.set("ZAD_ATTENTION_CAP", "1");
  try {
    assertEquals(await attentionTake(sb, "u", "push", false, { priority: "low", title: "t", topic: "عروض" }), false);
    assertEquals(args[0].p_priority, "low");
    assertEquals(args[0].p_title, "t");
    assertEquals(args[0].p_topic, "عروض");
    await attentionTake(sb, "u", "push");
    assertEquals(args[1].p_priority, "normal");
  } finally { Deno.env.delete("ZAD_ATTENTION_CAP"); }
});

Deno.test("attentionMeta: bills/dues/appointments high, offers/tips low, unknown normal", () => {
  assertEquals(attentionMeta("bill_due_soon").priority, "high");
  assertEquals(attentionMeta("appointment_tomorrow").priority, "high");
  assertEquals(attentionMeta("offer_nearby"), { priority: "low", topic: "عروض" });
  assertEquals(attentionMeta("daily_tip").priority, "low");
  assertEquals(attentionMeta("something_else").priority, "normal");
  assertEquals(attentionMeta(undefined).priority, "normal");
});
