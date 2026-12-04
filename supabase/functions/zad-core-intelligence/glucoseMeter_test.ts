import { assert, assertEquals } from "jsr:@std/assert@1";
import { freeAfterPaidKeys } from "../_shared/keyPool.ts";
import { readGlucoseMeter } from "./glucoseMeter.ts";

const answer = (o: unknown) => () => Promise.resolve(JSON.stringify(o));

Deno.test("health data never goes to a free model: no paid key, no model call at all", async () => {
  let calls = 0;
  const out = await readGlucoseMeter({ paid: false, vision: () => { calls++; return Promise.resolve("{}"); } });
  assertEquals(out, { reading: null, reason: "manual_only" });
  assertEquals(calls, 0);
  assertEquals(freeAfterPaidKeys((n) => (n === "ZAD_API_KEY_1" ? "free" : undefined)), []);
});

Deno.test("an unclear screen gives nothing to confirm", async () => {
  for (const raw of [{ value: 120, legible: false }, { value: null, legible: true }, { value: "120", legible: true }]) {
    assertEquals((await readGlucoseMeter({ paid: true, vision: answer(raw) })).reason, "unclear");
  }
  assertEquals((await readGlucoseMeter({ paid: true, vision: () => Promise.resolve("take 4 units") })).reading, null);
});

Deno.test("a clear screen gives numbers only — no model text reaches the patient", async () => {
  const out = await readGlucoseMeter({
    paid: true,
    vision: answer({ value: 7.2, unit: "mmol/L", time: "08:30", legible: true, note: "take 4 units of insulin" }),
  });
  assertEquals(out.reading, { value: 7.2, unit: "mmol_l", time: "08:30" });
  assert(!JSON.stringify(out).includes("insulin"));
});

Deno.test("the action is gated on the paid tier, never logged, and metered as a photo", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const block = src.slice(src.indexOf('case "analyze_glucose_meter"'), src.indexOf('case "analyze_document_image"'));
  assert(block.includes("paid: PAID_TIER"), block);
  assert(!block.includes("logged(") && !block.includes("Groq") && !block.includes("console."), block);
  const meter = await Deno.readTextFile(new URL("./meter.ts", import.meta.url));
  assert(meter.includes('"analyze_glucose_meter"'));
});
