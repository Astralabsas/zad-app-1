// Voice turns sample at a lower temperature than text turns (owner: the spoken reply wandered).
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";

Deno.env.set("ZAD_PROVIDER", "gemini");
Deno.env.set("ZAD_API_KEY_1", "k1");

const { callModel, turnTemperature, VOICE_TEMPERATURE, TEXT_TEMPERATURE } = await import("./callModel.ts");

const BASE = {
  model: "model-a",
  system: "s",
  tools: [{ name: "t", description: "d", input_schema: { type: "object", properties: {} } }],
  history: [{ role: "user" as const, text: "hi" }],
};

async function sentTemperature(extra: { temperature?: number }): Promise<number> {
  const original = globalThis.fetch;
  let sent = -1;
  globalThis.fetch = ((_i: string | URL | Request, init?: RequestInit) => {
    sent = JSON.parse(String(init?.body)).generationConfig.temperature;
    return Promise.resolve(new Response(JSON.stringify({
      candidates: [{ content: { parts: [{ text: "تمام" }] } }],
      usageMetadata: { promptTokenCount: 1, candidatesTokenCount: 1 },
    }), { status: 200 }));
  }) as typeof fetch;
  try {
    await callModel({ ...BASE, ...extra });
  } finally {
    globalThis.fetch = original;
  }
  return sent;
}

Deno.test("a voice turn is at most 0.2, a text turn stays 0.4", () => {
  assertEquals(turnTemperature(true) <= 0.2, true);
  assertEquals(VOICE_TEMPERATURE, 0.2);
  assertEquals(turnTemperature(false), TEXT_TEMPERATURE);
  assertEquals(TEXT_TEMPERATURE, 0.4);
});

Deno.test("the temperature reaches the Gemini request", async () => {
  assertEquals(await sentTemperature({ temperature: turnTemperature(true) }), 0.2);
  assertEquals(await sentTemperature({}), 0.4);
});
