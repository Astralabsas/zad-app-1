import { assertEquals } from "jsr:@std/assert@1";
import { type ChainStep, runVoiceChain, type VoiceChainStore } from "./voiceChain.ts";

function memStore() {
  const cool = new Map<string, number>();
  const store: VoiceChainStore = {
    cooledUntil: () => Promise.resolve(new Map(cool)),
    record: (id, _ok, until) => { if (until) cool.set(id, until); else cool.delete(id); return Promise.resolve(); },
  };
  return { store, cool };
}
const calls: string[] = [];
const step = (id: string, status: number | null, retryAfterSec?: number): ChainStep<string> => ({
  id,
  run: () => { calls.push(id); return Promise.resolve(status === 200 ? { ok: true, value: id } : { ok: false, status, retryAfterSec }); },
});

Deno.test("429 cools the provider and the next one speaks; cooled provider is skipped", async () => {
  calls.length = 0;
  const { store, cool } = memStore();
  let t = 1_000_000;
  const chain = (g: number) => [step("gemini", g), step("azure", 200)];
  assertEquals((await runVoiceChain(chain(429), store, () => t))?.id, "azure");
  assertEquals(cool.get("gemini"), t + 60 * 60_000);
  calls.length = 0;
  assertEquals((await runVoiceChain(chain(200), store, () => t))?.id, "azure");
  assertEquals(calls, ["azure"]);
  t += 60 * 60_000 + 1; // reset passed: gemini is back first
  assertEquals((await runVoiceChain(chain(200), store, () => t))?.id, "gemini");
});

Deno.test("Retry-After and 5xx set their own cooldowns", async () => {
  const { store, cool } = memStore();
  await runVoiceChain([step("a", 429, 90), step("b", 503), step("c", 200)], store, () => 0);
  assertEquals(cool.get("a"), 90_000);
  assertEquals(cool.get("b"), 5 * 60_000);
});

Deno.test("all cooled or all failing: null so callers fall back to text", async () => {
  const { store } = memStore();
  assertEquals(await runVoiceChain([step("a", 429), step("b", 500)], store, () => 0), null);
  assertEquals(await runVoiceChain([step("a", 200), step("b", 200)], store, () => 1), null); // both still cooling
});

Deno.test("order: first healthy provider wins; a 400 does not cool", async () => {
  calls.length = 0;
  const { store, cool } = memStore();
  assertEquals((await runVoiceChain([step("a", 400), step("b", 200), step("c", 200)], store, () => 0))?.id, "b");
  assertEquals(calls, ["a", "b"]);
  assertEquals(cool.size, 0);
});

Deno.test("missed says why each step stayed silent, resting and thrown ones too", async () => {
  const { store } = memStore();
  await runVoiceChain([step("a", 429)], store, () => 0);
  const boom = { id: "b", run: () => Promise.reject(new DOMException("slow", "AbortError")) };
  const missed: string[] = [];
  assertEquals(await runVoiceChain([step("a", 200), boom], store, () => 1, null, missed), null);
  assertEquals(missed, ["a:resting", "b:AbortError"]);
});
