import { assertEquals } from "jsr:@std/assert@1";
import { cancelThenPlanCorrection, PENDING_CANCELLED_NOTE, withCancelNote } from "./negatedPayday.ts";

function spies(spendHas: boolean, toolHas: boolean) {
  const calls: string[] = [];
  return {
    calls,
    cancelers: [
      async () => { calls.push("spend"); return spendHas; },
      async () => { calls.push("tool"); return toolHas; },
    ],
  };
}

Deno.test("pending spend + «لا قبضت يوم 26»: spend cancelled, correction day 26, tool untouched", async () => {
  const s = spies(true, true);
  assertEquals(await cancelThenPlanCorrection("لا قبضت يوم 26", s.cancelers), { correctionDay: 26, cancelled: true });
  assertEquals(s.calls, ["spend"]);
});

Deno.test("pending tool only + «لأ بقبض يوم ٢٦»: tool cancelled after spend finds nothing", async () => {
  const s = spies(false, true);
  assertEquals(await cancelThenPlanCorrection("لأ بقبض يوم ٢٦", s.cancelers), { correctionDay: 26, cancelled: true });
  assertEquals(s.calls, ["spend", "tool"]);
});

Deno.test("nothing pending: still the correction, cancelled=false", async () => {
  const s = spies(false, false);
  assertEquals(await cancelThenPlanCorrection("لا قبضت يوم 26", s.cancelers), { correctionDay: 26, cancelled: false });
});

Deno.test("no negation or no day: nothing is cancelled", async () => {
  for (const t of ["قبضت يوم 26", "لا", "لا مش عايز", "ايوه قبضت يوم 26", "لا قبضت يوم 32"]) {
    const s = spies(true, true);
    assertEquals(await cancelThenPlanCorrection(t, s.cancelers), null, t);
    assertEquals(s.calls, [], t);
  }
});

Deno.test("one reply: cancel note comes first, only when something was cancelled", () => {
  assertEquals(withCancelNote(["الدورة بقت من يوم 26"], true), [PENDING_CANCELLED_NOTE, "الدورة بقت من يوم 26"]);
  assertEquals(withCancelNote(["x"], false), ["x"]);
});
