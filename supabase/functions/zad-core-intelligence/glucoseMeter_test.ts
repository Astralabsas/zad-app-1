import { assert, assertEquals } from "jsr:@std/assert@1";
import { freeAfterPaidKeys } from "../_shared/keyPool.ts";
import { readGlucoseMeter } from "./glucoseMeter.ts";

const answer = (o: unknown) => () => Promise.resolve(JSON.stringify(o));

Deno.test("free pool stays closed for customer data (keyPool), and a missing paid key is not a failure here", async () => {
  assertEquals(freeAfterPaidKeys((n) => (n === "ZAD_API_KEY_1" ? "free" : undefined)), []);
  const out = await readGlucoseMeter({ vision: () => Promise.resolve(null) });
  assertEquals(out.reading, null);
});

Deno.test("an unclear screen gives nothing to confirm", async () => {
  for (const raw of [{ value: 120, legible: false }, { value: null, legible: true }, { value: "HI", legible: true }, { value: "LO" }, { value: "1,200" }, { value: "12,34" }]) {
    assertEquals((await readGlucoseMeter({ vision: answer(raw) })).reason, "unclear");
  }
  assertEquals((await readGlucoseMeter({ vision: () => Promise.resolve("take 4 units") })).reading, null);
});

Deno.test("a clear screen gives numbers only — no model text reaches the patient", async () => {
  const out = await readGlucoseMeter({
    vision: answer({ value: 7.2, unit: "mmol/L", time: "08:30", legible: true, note: "take 4 units of insulin" }),
  });
  assertEquals(out.reading, { value: 7.2, unit: "mmol_l", time: "08:30" });
  assert(!JSON.stringify(out).includes("insulin"));
});

Deno.test("the action is never logged, never gated on a paid key, and, and metered as a photo", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const block = src.slice(src.indexOf('case "analyze_glucose_meter"'), src.indexOf('case "analyze_document_image"'));
  assert(!block.includes("PAID_TIER") && block.includes('callVisionModel("glucose"'), block);
  assert(!block.includes("logged(") && !block.includes("Groq") && !block.includes("console."), block);
  const meter = await Deno.readTextFile(new URL("./meter.ts", import.meta.url));
  assert(meter.includes('"analyze_glucose_meter"'));
});

Deno.test("real model answers: string or Arabic-digit values, comma decimals, spelled units, missing legible flag", async () => {
  const read = async (o: unknown) => (await readGlucoseMeter({ vision: answer(o) })).reading;
  assertEquals(await read({ value: "120", unit: "mg/dL", legible: true }), { value: 120, unit: "mg_dl", time: null });
  assertEquals(await read({ value: "7,2", unit: "mmol/l", legible: true }), { value: 7.2, unit: "mmol_l", time: null });
  assertEquals(await read({ value: "١٢٠", unit: "mg_dl" }), { value: 120, unit: "mg_dl", time: null });
  assertEquals(await read({ value: 6.1, unit: "mmol", legible: true }), { value: 6.1, unit: "mmol_l", time: null });
});

Deno.test("a refused photo leaves its status in the log, and nothing of the photo", async () => {
  const { callGroqVision } = await import("./visionLanes.ts");
  const seen: string[] = [];
  const warn = console.warn;
  console.warn = (...a: unknown[]) => void seen.push(a.join(" "));
  try {
    const out = await callGroqVision({
      keys: ["secret-key"], models: ["m1"], systemPrompt: "s", userPrompt: "u", imageBase64: "PHOTO", mimeType: "image/jpeg",
      fetchFn: () => Promise.resolve(new Response(JSON.stringify({ error: { code: "rate_limit_exceeded", message: "secret-key PHOTO" } }), { status: 429 })),
    });
    assertEquals(out, null);
  } finally {
    console.warn = warn;
  }
  assertEquals(seen, ["[vision] groq m1 refused: 429 rate_limit_exceeded"]);
});
