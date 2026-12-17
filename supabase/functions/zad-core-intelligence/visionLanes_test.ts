import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  acceptorFor, callGroqVision, freePoolAllowed, fridgeAccept, groqVisionModels, receiptReconciles, routeVision, visionKeys,
  visionOrder, type VisionKind,
} from "./visionLanes.ts";

const env = (m: Record<string, string>) => (n: string) => m[n];
const ENV = env({ ZAD_PAID_KEY_1: "p1", ZAD_PAID_KEY_2: "p2", ZAD_API_KEY_1: "free1", GROQ_API_KEY_1: "g1", GROQ_API_KEY_2: "g2" });
const HEALTH: VisionKind[] = ["glucose", "medicine", "prescription"];
const FRIDGE_OK = JSON.stringify({ items: [{ name: "لبن", quantity: 1, unit: "علبة", category: "الألبان" }] });
const RECEIPT_OK = JSON.stringify({ total: 30, items: [{ name: "أ", price: 10, quantity: 2 }, { name: "ب", price: 10, quantity: 1 }] });

const ALL: VisionKind[] = ["fridge", "receipt", "glucose", "medicine", "prescription", "timetable", "statement"];
const SENSITIVE: VisionKind[] = ["glucose", "medicine", "prescription", "statement", "timetable"];
const NON_HEALTH_FREE: VisionKind[] = ["fridge", "receipt", "timetable"];

function spies(o: { paid?: string | null; groq?: string | null; free?: string | null }) {
  const calls: string[] = [];
  const lane = (name: "paid" | "groq" | "free") => o[name] === undefined ? undefined : () => { calls.push(name); return Promise.resolve(o[name] as string | null); };
  return { calls, io: { paid: lane("paid"), groq: lane("groq"), free: lane("free") } };
}

Deno.test("keys: Groq pool for every kind, paid optional, free pool never in visionKeys", () => {
  for (const k of ALL) {
    assertEquals(visionKeys(k, ENV), { paid: ["p1", "p2"], groq: ["g1", "g2"] });
    assertEquals(visionKeys(k, env({ ZAD_API_KEY_1: "free1", GROQ_API_KEY_1: "g1" })), { paid: [], groq: ["g1"] });
  }
});

Deno.test("order: no paid key => Groq first, then free for non-health only; never a 'no lane' state because paid is missing", () => {
  const have = { paid: false, groq: true, free: true };
  for (const k of NON_HEALTH_FREE) assertEquals(visionOrder(k, have), ["groq", "free"]);
  for (const k of ["glucose", "medicine", "prescription", "statement"] as VisionKind[]) assertEquals(visionOrder(k, have), ["groq"]);
});

Deno.test("order: paid key present => sensitive kinds go paid first, others stay Groq first", () => {
  const have = { paid: true, groq: true, free: true };
  for (const k of SENSITIVE) assertEquals(visionOrder(k, have).slice(0, 2), ["paid", "groq"], k);
  for (const k of ["fridge", "receipt"] as VisionKind[]) assertEquals(visionOrder(k, have), ["groq", "paid", "free"]);
  assertEquals(visionOrder("timetable", have), ["paid", "groq", "free"]);
});

Deno.test("health kinds never reach the free Gemini pool, whatever fails", async () => {
  for (const k of ["glucose", "medicine", "prescription", "statement"] as VisionKind[]) {
    assert(!freePoolAllowed(k));
    for (const paid of [undefined, null]) {
      const s = spies({ paid, groq: null, free: "FREE" });
      const out = await routeVision(k, { ...s.io, accept: () => true });
      assertEquals(out, { content: null, lane: null }, k);
      assert(!s.calls.includes("free"), `${k} reached the free pool`);
    }
  }
});

Deno.test("no paid key: a failing Groq never throws or yields a missing-key error, it falls to free (non-health) or to a clean null", async () => {
  for (const k of ALL) {
    const s = spies({ groq: null, free: "FREE" });
    const out = await routeVision(k, s.io);
    assertEquals(out.content, freePoolAllowed(k) ? "FREE" : null, k);
  }
  // a lane that throws is just a failed lane
  const out = await routeVision("fridge", { groq: () => Promise.reject(new Error("boom")), free: () => Promise.resolve("FREE") });
  assertEquals(out, { content: "FREE", lane: "free" });
});

Deno.test("Groq answers: nothing else is touched, for every kind", async () => {
  for (const k of ALL) {
    const s = spies({ paid: "PAID", groq: FRIDGE_OK, free: "FREE" });
    const out = await routeVision(k, { ...s.io, accept: acceptorFor(k) === receiptReconciles ? () => true : undefined });
    if (SENSITIVE.includes(k)) {
      assertEquals(out.lane, "paid", k);
      assertEquals(s.calls, ["paid"]);
    } else {
      assertEquals(out.lane, "groq", k);
      assertEquals(s.calls, ["groq"]);
    }
  }
});

Deno.test("no paid key: sensitive kinds are read by Groq", async () => {
  for (const k of SENSITIVE) {
    const s = spies({ groq: FRIDGE_OK });
    assertEquals((await routeVision(k, s.io)).lane, "groq", k);
  }
});

Deno.test("fridge: bad schema or empty list on Groq falls down the chain (paid, then free last)", async () => {
  for (const bad of [null, "not json", JSON.stringify({ items: [] }), JSON.stringify({ items: [{ qty: 1 }] })]) {
    const s = spies({ paid: null, groq: bad, free: "FREE" });
    const out = await routeVision("fridge", { ...s.io, accept: fridgeAccept });
    assertEquals(out, { content: "FREE", lane: "free" });
    assertEquals(s.calls, ["groq", "paid", "free"]);
  }
});

Deno.test("receipt: Groq reply is kept only if it reconciles; otherwise it falls back, never persisted", async () => {
  const good = spies({ groq: RECEIPT_OK, paid: "PAID" });
  assertEquals((await routeVision("receipt", { ...good.io, accept: receiptReconciles })).lane, "groq");
  assertEquals(good.calls, ["groq"]);
  const wrong = JSON.stringify({ total: 99, items: [{ name: "أ", price: 10, quantity: 2 }] });
  const bad = spies({ groq: wrong, paid: "PAID" });
  assertEquals(await routeVision("receipt", { ...bad.io, accept: receiptReconciles }), { content: "PAID", lane: "paid" });
  const none = spies({ groq: wrong, free: null });
  assertEquals(await routeVision("receipt", { ...none.io, accept: receiptReconciles }), { content: null, lane: null });
  assertEquals(acceptorFor("receipt"), receiptReconciles);
});

Deno.test("other kinds: a Groq reply that is not a JSON object falls down the chain", () => {
  for (const k of ["glucose", "medicine", "prescription", "timetable", "statement"] as VisionKind[]) {
    assert(acceptorFor(k)('{"a":1}'));
    assert(!acceptorFor(k)("sorry, cannot read"));
  }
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
    keys: ["g1", "g2"], models: ["qwen/qwen3.8-27b"], systemPrompt: "s", userPrompt: "u",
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

Deno.test("callGroqVision: 404 on a model id moves to the next model id, then fails clean (null)", async () => {
  const models: string[] = [];
  const fetchFn = ((_u: string, init: RequestInit) => {
    const m = JSON.parse(String(init.body)).model as string;
    models.push(m);
    return Promise.resolve(m === "good/model"
      ? new Response(JSON.stringify({ choices: [{ message: { content: FRIDGE_OK } }] }), { status: 200 })
      : new Response("{}", { status: 404 }));
  }) as unknown as typeof fetch;
  const base = { keys: ["g1", "g2", "g3"], systemPrompt: "s", userPrompt: "u", imageBase64: "AA", mimeType: "image/jpeg", fetchFn };
  assertEquals(await callGroqVision({ ...base, models: ["gone/one", "good/model"] }), FRIDGE_OK);
  // a bad model id is model-wide: one request, not one per key
  assertEquals(models, ["gone/one", "good/model"]);
  assertEquals(await callGroqVision({ ...base, models: ["gone/one", "gone/two"] }), null);
  assertEquals(await callGroqVision({ ...base, keys: [], models: ["good/model"] }), null);
});

Deno.test("groqVisionModels: override first, documented default always present, no duplicates", () => {
  assertEquals(groqVisionModels(undefined)[0], "qwen/qwen3.8-27b");
  assertEquals(groqVisionModels("my/model").slice(0, 2), ["my/model", "qwen/qwen3.8-27b"]);
  assertEquals(new Set(groqVisionModels("qwen/qwen3.8-27b")).size, groqVisionModels("qwen/qwen3.8-27b").length);
});

Deno.test("index.ts: no paid-key guard, no paidOnly, health misses answer 200 not 503", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  assert(!src.includes("paidOnly: true") && !src.includes("opts.paidOnly"));
  assert(!src.includes("customer photos never use the free pool"));
  assert(/analyze_glucose_meter[\s\S]{0,1200}manual_only[\s\S]{0,200}VISION_RETRY/.test(src));
  assert(/analyze_medicine_image[\s\S]{0,900}medicine: null, \.\.\.VISION_RETRY/.test(src));
  assert(/identify_medicine_image[\s\S]{0,900}isBox \? \{ medicine: null, \.\.\.VISION_RETRY \} : \{ lines: null, \.\.\.VISION_RETRY \}/.test(src));
});

Deno.test("every callVisionModel call in index.ts names its kind, and the health ones name health kinds", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const calls = [...src.matchAll(/callVisionModel\(\s*(\(kind === "prescription" \? "prescription" : "timetable"\)|isBox \? "medicine" : "prescription"|"[a-z]+")/g)].map((m) => m[1]);
  // a call that names no kind (a bare variable) would be missed above; only the definition and the log line may differ
  assertEquals((src.match(/=> callVisionModel\(|await callVisionModel\(/g) ?? []).length, 7);
  assertEquals(calls.sort(), ['"fridge"', '"glucose"', '"medicine"', '"receipt"', '"statement"', '(kind === "prescription" ? "prescription" : "timetable")', 'isBox ? "medicine" : "prescription"']);
  // the glucose case must not hand Groq anything: its call site names "glucose"
  assert(/analyze_glucose_meter[\s\S]{0,900}callVisionModel\("glucose"/.test(src));
  assert(/analyze_medicine_image[\s\S]{0,900}callVisionModel\("medicine"/.test(src));
});
