import { assertEquals } from "jsr:@std/assert@1";
import { awarePick, type Candidate, type Context } from "./awarePick.ts";

const baseCtx: Context = {
  nowHour: 14,
  sleepFrom: 23,
  sleepTo: 7,
  capLeft: 5,
  saidKeys: [],
  mutedKinds: [],
};

const makeCand = (overrides: Partial<Candidate> = {}): Candidate => ({
  key: "cand-1",
  kind: "schedule",
  text: "Important meeting in 30 minutes",
  value: 0.8,
  urgency: 0.7,
  confidence: 0.8,
  reasons: ["Calendar alert"],
  alternatives: ["Snooze 10m"],
  ...overrides,
});

Deno.test("empty candidates list returns null", () => {
  const pick = awarePick([], baseCtx);
  assertEquals(pick, null);
});

Deno.test("cap 0 is quiet when no urgent health candidates", () => {
  const cand = makeCand();
  const pick = awarePick([cand], { ...baseCtx, capLeft: 0 });
  assertEquals(pick, null);
});

Deno.test("sleep wrap 23..7 at 2 is quiet, at 8 speaks", () => {
  const cand = makeCand();
  const quietPick = awarePick([cand], { ...baseCtx, nowHour: 2, sleepFrom: 23, sleepTo: 7 });
  assertEquals(quietPick, null);

  const speakPick = awarePick([cand], { ...baseCtx, nowHour: 8, sleepFrom: 23, sleepTo: 7 });
  assertEquals(speakPick?.key, "cand-1");
});

Deno.test("urgent health passes sleep and cap 0", () => {
  const healthCand = makeCand({
    key: "heart-rate-spike",
    kind: "health",
    urgency: 0.95,
    value: 0.9,
    confidence: 0.9,
    text: "Abnormal heart rate detected",
  });
  const normalCand = makeCand({ key: "normal-schedule" });

  const sleepPick = awarePick([normalCand, healthCand], {
    ...baseCtx,
    nowHour: 3,
    sleepFrom: 23,
    sleepTo: 7,
  });
  assertEquals(sleepPick?.key, "heart-rate-spike");

  const capZeroPick = awarePick([normalCand, healthCand], {
    ...baseCtx,
    capLeft: 0,
  });
  assertEquals(capZeroPick?.key, "heart-rate-spike");
});

Deno.test("said, muted, low-confidence, and blank text are dropped", () => {
  const said = makeCand({ key: "said-key" });
  const muted = makeCand({ key: "muted-cand", kind: "stock" });
  const lowConf = makeCand({ key: "low-conf", confidence: 0.49 });
  const blankText = makeCand({ key: "blank-cand", text: "   \t \n " });

  const pick = awarePick([said, muted, lowConf, blankText], {
    ...baseCtx,
    saidKeys: ["said-key"],
    mutedKinds: ["stock"],
  });
  assertEquals(pick, null);
});

Deno.test("threshold 0.55 enforced", () => {
  // score = 0.5*0.5 + 0.3*0.5 + 0.2*0.6 = 0.25 + 0.15 + 0.12 = 0.52 (< 0.55)
  const belowThreshold = makeCand({ value: 0.5, urgency: 0.5, confidence: 0.6 });
  assertEquals(awarePick([belowThreshold], baseCtx), null);

  // score = 0.5*0.6 + 0.3*0.5 + 0.2*0.5 = 0.30 + 0.15 + 0.10 = 0.55 (>= 0.55)
  const atThreshold = makeCand({ value: 0.6, urgency: 0.5, confidence: 0.5 });
  const pick = awarePick([atThreshold], baseCtx);
  assertEquals(pick?.score, 0.55);
});

Deno.test("tie rules: higher score, then higher urgency, then key asc", () => {
  // Same score: 0.5*0.7 + 0.3*0.5 + 0.2*0.75 = 0.35 + 0.15 + 0.15 = 0.65
  // Same score: 0.5*0.64 + 0.3*0.6 + 0.2*0.75 = 0.32 + 0.18 + 0.15 = 0.65
  const candUrgent = makeCand({
    key: "z-cand",
    value: 0.64,
    urgency: 0.6,
    confidence: 0.75,
  });
  const candLessUrgent = makeCand({
    key: "a-cand",
    value: 0.7,
    urgency: 0.5,
    confidence: 0.75,
  });
  const tieUrgencyPick = awarePick([candLessUrgent, candUrgent], baseCtx);
  assertEquals(tieUrgencyPick?.key, "z-cand");

  // Identical score and urgency -> key asc
  const candKeyA = makeCand({ key: "alpha", value: 0.8, urgency: 0.7, confidence: 0.8 });
  const candKeyB = makeCand({ key: "beta", value: 0.8, urgency: 0.7, confidence: 0.8 });
  const tieKeyPick = awarePick([candKeyB, candKeyA], baseCtx);
  assertEquals(tieKeyPick?.key, "alpha");
});

Deno.test("reasons max 2 and alternatives max 3 trimmed non-empty", () => {
  const cand = makeCand({
    reasons: ["  r1  ", "", "   ", "r2", "r3"],
    alternatives: ["  ", "alt1", " alt2 ", "alt3", "alt4"],
  });
  const pick = awarePick([cand], baseCtx);
  assertEquals(pick?.reasons, ["r1", "r2"]);
  assertEquals(pick?.alternatives, ["alt1", "alt2", "alt3"]);
});
