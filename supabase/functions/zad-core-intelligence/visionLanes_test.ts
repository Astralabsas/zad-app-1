import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import {
  callGroqVision, fridgeAccept, groqRole, receiptReconciles, routeVision, visionKeys, type VisionKind,
} from "./visionLanes.ts";

const env = (m: Record<string, string>) => (n: string) => m[n];
const ENV = env({ ZAD_PAID_KEY_1: "p1", ZAD_PAID_KEY_2: "p2", ZAD_API_KEY_1: "free1", GROQ_API_KEY_1: "g1", GROQ_API_KEY_2: "g2" });
const HEALTH: VisionKind[] = ["glucose", "medicine", "prescription"];
const FRIDGE_OK = JSON.stringify({ items: [{ name: "لبن", quantity: 1, unit: "علبة", category: "الألبان" }] });
const RECEIPT_OK = JSON.stringify({ total: 30, items: [{ name: "أ", price: 10, quantity: 2 }, { name: "ب", price: 10, quantity: 1 }] });

function spies(g: string | null, q: string | null) {
  const calls: string[] = [];
  return {
    calls,
    io: {
      gemini: () => { calls.push("gemini"); return Promise.resolve(g); },
      groq: () => { calls.push("groq"); return Promise.resolve(q); },
    },
  };
}

Deno.test("keys: customer photos get paid Gemini keys only, never the free pool", () => {
  for (const k of ["fridge", "receipt", ...HEALTH] as VisionKind[]) assertEquals(visionKeys(k, ENV).gemini, ["p1", "p2"]);
  assertEquals(visionKeys("fridge", env({ ZAD_API_KEY_1: "free1" })).gemini, []);
});

Deno.test("keys: Groq keys only for fridge and receipt", () => {
  assertEquals(visionKeys("fridge", ENV).groq, ["g1", "g2"]);
  assertEquals(visionKeys("receipt", ENV).groq, ["g1", "g2"]);
  for (const k of [...HEALTH, "timetable", "statement"] as VisionKind[]) assertEquals(visionKeys(k, ENV).groq, []);
});

Deno.test("fridge: Groq first, Gemini not touched when Groq answers well", async () => {
  const s = spies("GEM", FRIDGE_OK);
  const out = await routeVision("fridge", { ...s.io, accept: fridgeAccept });
  assertEquals(out.lane, "groq");
  assertEquals(s.calls, ["groq"]);
});

Deno.test("fridge: Groq failure or bad schema falls to paid Gemini", async () => {
  for (const bad of [null, "not json", JSON.stringify({ items: [] }), JSON.stringify({ items: [{ qty: 1 }] })]) {
    const s = spies("GEM", bad);
    const out = await routeVision("fridge", { ...s.io, accept: fridgeAccept });
    assertEquals(out, { content: "GEM", lane: "gemini" });
    assertEquals(s.calls, ["groq", "gemini"]);
  }
});

Deno.test("receipt: paid Gemini first, Groq not called when Gemini answers", async () => {
  const s = spies("GEM", RECEIPT_OK);
  const out = await routeVision("receipt", { ...s.io, accept: receiptReconciles });
  assertEquals(out, { content: "GEM", lane: "gemini" });
  assertEquals(s.calls, ["gemini"]);
});

Deno.test("receipt: Gemini down, Groq backup accepted only when it reconciles", async () => {
  const good = spies(null, RECEIPT_OK);
  assertEquals((await routeVision("receipt", { ...good.io, accept: receiptReconciles })).lane, "groq");
  assertEquals(good.calls, ["gemini", "groq"]);
  const wrong = spies(null, JSON.stringify({ total: 99, items: [{ name: "أ", price: 10, quantity: 2 }] }));
  assertEquals(await routeVision("receipt", { ...wrong.io, accept: receiptReconciles }), { content: null, lane: null });
});

Deno.test("reconciliation: totals, tolerance, schema", () => {
  assert(receiptReconciles(RECEIPT_OK));
  // price as line total (sum of prices) also reconciles
  assert(receiptReconciles(JSON.stringify({ total: 20, items: [{ name: "أ", price: 10, quantity: 2 }] })));
  assert(receiptReconciles(JSON.stringify({ total: 100.4, items: [{ name: "أ", price: 100, quantity: 1 }] })));
  assert(receiptReconciles(JSON.stringify({ total: 110, deliveryFee: 10, items: [{ name: "أ", price: 100, quantity: 1 }] })));
  assert(!receiptReconciles(JSON.stringify({ total: 105, items: [{ name: "أ", price: 100, quantity: 1 }] })));
  assert(!receiptReconciles(JSON.stringify({ total: 0, items: [{ name: "أ", price: 0, quantity: 1 }] })));
  assert(!receiptReconciles(JSON.stringify({ total: 50, items: [] })));
  assert(!receiptReconciles(JSON.stringify({ total: "50", items: [{ name: "أ", price: 50 }] })));
  assert(!receiptReconciles(JSON.stringify({ total: 50, items: [{ name: "أ", price: "50" }] })));
  assert(!receiptReconciles("no json"));
});

Deno.test("health and other private photos never reach Groq, even if a Groq lane is handed in", async () => {
  for (const k of [...HEALTH, "timetable", "statement"] as VisionKind[]) {
    assertEquals(groqRole(k), "never");
    for (const g of ["GEM", null]) {
      const s = spies(g, FRIDGE_OK);
      await routeVision(k, { ...s.io, accept: () => true });
      assert(!s.calls.includes("groq"), `${k} reached Groq`);
    }
  }
});

Deno.test("callGroqVision refuses health kinds before any request", async () => {
  let fetched = 0;
  const fetchFn = (() => { fetched++; return Promise.resolve(new Response("{}")); }) as typeof fetch;
  for (const k of HEALTH) {
    await assertRejects(() => callGroqVision({
      kind: k, keys: ["g1"], model: "m", systemPrompt: "s", userPrompt: "u", imageBase64: "AA", mimeType: "image/jpeg", fetchFn,
    }));
  }
  assertEquals(fetched, 0);
});

Deno.test("callGroqVision: image_url body, key rotation past a 429, no network", async () => {
  const seen: { auth: string; body: Record<string, unknown> }[] = [];
  const fetchFn = ((_u: string, init: RequestInit) => {
    const auth = (init.headers as Record<string, string>)["Authorization"];
    seen.push({ auth, body: JSON.parse(String(init.body)) });
    return Promise.resolve(seen.length === 1
      ? new Response(JSON.stringify({ error: "rate" }), { status: 429 })
      : new Response(JSON.stringify({ choices: [{ message: { content: FRIDGE_OK } }] }), { status: 200 }));
  }) as unknown as typeof fetch;
  const out = await callGroqVision({
    kind: "fridge", keys: ["g1", "g2"], model: "qwen/qwen3.8-27b", systemPrompt: "s", userPrompt: "u",
    imageBase64: "QUJD", mimeType: "image/png", fetchFn,
  });
  assertEquals(out, FRIDGE_OK);
  assertEquals(seen.length, 2);
  assert(seen[0].auth !== seen[1].auth);
  const content = (seen[1].body.messages as { content: { type: string; image_url?: { url: string } }[] }[])[1].content;
  assertEquals(content[1].image_url?.url, "data:image/png;base64,QUJD");
  assertEquals(seen[1].body.response_format, { type: "json_object" });
  assertEquals(seen[1].body.model, "qwen/qwen3.8-27b");
});

Deno.test("every callVisionModel call in index.ts names its kind, and the health ones name health kinds", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const calls = [...src.matchAll(/callVisionModel\(\s*(\(kind === "prescription" \? "prescription" : "timetable"\)|"[a-z]+")/g)].map((m) => m[1]);
  // a call that names no kind (a bare variable) would be missed above; only the definition and the log line may differ
  assertEquals((src.match(/=> callVisionModel\(|await callVisionModel\(/g) ?? []).length, 6);
  assertEquals(calls.sort(), ['"fridge"', '"glucose"', '"medicine"', '"receipt"', '"statement"', '(kind === "prescription" ? "prescription" : "timetable")']);
  // the glucose case must not hand Groq anything: its call site names "glucose"
  assert(/analyze_glucose_meter[\s\S]{0,900}callVisionModel\("glucose"/.test(src));
  assert(/analyze_medicine_image[\s\S]{0,900}callVisionModel\("medicine"/.test(src));
});
