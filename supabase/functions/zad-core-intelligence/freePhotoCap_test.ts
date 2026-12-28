// بعد صور اليوم المجانية كل صورة بإعلان (قرار المالك ٢٨/١٢، 20261234181000). العدّ نفسه في photo_after_three_is_an_ad_test.sql.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { meterFor, openGate, type Rpc, settleCharge } from "./meter.ts";

function rpc(answers: Record<string, unknown>, calls: string[]): Rpc {
  return (fn) => {
    calls.push(fn);
    return Promise.resolve({ data: answers[fn] ?? null, error: null });
  };
}
const scan = meterFor("analyze_receipt")!;
const charged = (free_photo: boolean) => ({
  zad_entitlement_consume: { allowed: true, reason: "quota", charge_id: "c1", free_photo },
});

Deno.test("today's free photos are used up: 402, the answer every app version opens the ad for", async () => {
  const calls: string[] = [];
  const gate = await openGate(rpc({ zad_entitlement_consume: { allowed: false, reason: "image_day_cap" } }, calls), "u", scan);
  assertEquals([gate.refusal?.status, gate.refusal?.body.error], [402, "no_attempts"]);
  assert(!calls.some((c) => c.includes("refund")), "nothing was charged, nothing goes back");
});

Deno.test("a failed or empty read gives the photo back; a good one keeps it", async () => {
  const calls: string[] = [];
  const run = rpc(charged(true), calls);
  const gate = await openGate(run, "u", scan);
  assert(gate.freePhoto);
  await settleCharge(run, gate, "u", false);
  assert(!calls.includes("zad_free_photo_refund"));
  await settleCharge(run, gate, "u", true);
  assert(calls.includes("zad_free_photo_refund") && calls.includes("zad_energy_refund"));
});

Deno.test("a photo paid for with an ad goes back to the balance, not to the day's free ones", async () => {
  const calls: string[] = [];
  const run = rpc(charged(false), calls);
  await settleCharge(run, await openGate(run, "u", scan), "u", true);
  assert(calls.includes("zad_energy_refund"));
  assert(!calls.includes("zad_free_photo_refund"));
});

Deno.test("a paid account pays nothing here", async () => {
  assertEquals(await openGate(rpc({ zad_entitlement_consume: { allowed: true, reason: "unlimited" } }, []), "u", scan), {});
});
