import { assertEquals } from "jsr:@std/assert@1";
import { awarePick, type Candidate, type Context } from "./awarePick.ts";

function makeCand(overrides: Partial<Candidate> = {}): Candidate {
  return {
    key: "k1",
    kind: "money",
    text: "msg",
    value: 0.5,
    urgency: 0.5,
    confidence: 0.8,
    reasons: ["r1", "r2", "r3"],
    alternatives: ["a1", "a2", "a3", "a4"],
    ...overrides,
  };
}

Deno.test("quiet when empty list", () => {
  const ctx: Context = {
    nowHour: 10,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 5,
    saidKeys: [],
    mutedKinds: [],
  };
  assertEquals(awarePick([], ctx), null);
});

Deno.test("quiet when capLeft <= 0", () => {
  const ctx: Context = {
    nowHour: 10,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 0,
    saidKeys: [],
    mutedKinds: [],
  };
  const cand = makeCand({ key: "k1", value: 1, urgency: 1, confidence: 1 });
  assertEquals(awarePick([cand], ctx), null);
});

Deno.test("sleep wrap quiet and speak after", () => {
  const ctxSleep: Context = {
    nowHour: 2,
    sleepFrom: 23,
    sleepTo: 7,
    capLeft: 5,
    saidKeys: [],
    mutedKinds: [],
  };
  const ctxAwake: Context = { ...ctxSleep, nowHour: 8 };
  const cand = makeCand({ key: "k1", value: 1, urgency: 1, confidence: 1 });
  assertEquals(awarePick([cand], ctxSleep), null);
  const pick = awarePick([cand], ctxAwake);
  assertEquals(pick?.key, "k1");
});

Deno.test("urgent health passes sleep and cap", () => {
  const ctx: Context = {
    nowHour: 3,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 0,
    saidKeys: [],
    mutedKinds: [],
  };
  const cand = makeCand({
    key: "h1",
    kind: "health",
    urgency: 0.95,
    value: 0,
    confidence: 0.4, // low confidence but health urgent overrides
  });
  const pick = awarePick([cand], ctx);
  assertEquals(pick?.key, "h1");
});

Deno.test("filter said, muted, low confidence, blank text", () => {
  const base: Candidate = makeCand({ key: "k1", text: "ok" });
  const ctx: Context = {
    nowHour: 10,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 5,
    saidKeys: ["k1"],
    mutedKinds: ["money"],
  };
  const lowConf = makeCand({ key: "k2", confidence: 0.4 });
  const blank = makeCand({ key: "k3", text: "   " });
  assertEquals(awarePick([base, lowConf, blank], ctx), null);
});

Deno.test("score threshold 0.55", () => {
  const ctx: Context = {
    nowHour: 10,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 5,
    saidKeys: [],
    mutedKinds: [],
  };
  // score = 0.5*0.4 +0.3*0.4+0.2*0.8 = 0.2+0.12+0.16=0.48 <0.55
  const low = makeCand({ key: "k1", value: 0.4, urgency: 0.4, confidence: 0.8 });
  assertEquals(awarePick([low], ctx), null);
  // increase to reach threshold
  const ok = makeCand({ key: "k2", value: 0.8, urgency: 0.6, confidence: 0.9 });
  const pick = awarePick([ok], ctx);
  assertEquals(pick?.key, "k2");
});

Deno.test("tie-breaking by urgency then key", () => {
  const ctx: Context = {
    nowHour: 10,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 5,
    saidKeys: [],
    mutedKinds: [],
  };
  const a = makeCand({ key: "a", value: 0.8, urgency: 0.5, confidence: 0.9 });
  const b = makeCand({ key: "b", value: 0.8, urgency: 0.5, confidence: 0.9 });
  const c = makeCand({ key: "c", value: 0.8, urgency: 0.6, confidence: 0.9 });
  // a vs b same urgency, key a wins
  assertEquals(awarePick([b, a], ctx)?.key, "a");
  // c higher urgency wins
  assertEquals(awarePick([a, c], ctx)?.key, "c");
});

Deno.test("reasons and alternatives caps", () => {
  const ctx: Context = {
    nowHour: 10,
    sleepFrom: 22,
    sleepTo: 6,
    capLeft: 5,
    saidKeys: [],
    mutedKinds: [],
  };
  const cand = makeCand({
    key: "k1",
    reasons: [" r1 ", " ", "r2", "r3"],
    alternatives: [" a1 ", " ", "a2", "a3", "a4"],
  });
  const pick = awarePick([cand], ctx);
  assertEquals(pick?.reasons, ["r1", "r2"]);
  assertEquals(pick?.alternatives, ["a1", "a2", "a3"]);
});
