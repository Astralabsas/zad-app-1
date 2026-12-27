import { assertEquals } from "jsr:@std/assert@1";
import { boundedAct, type Action, type Limits } from "./boundedAct.ts";

function makeAction(partial: Partial<Action>): Action {
  return {
    kind: "remind",
    reversible: true,
    confidence: 1,
    ...partial,
  };
}

function makeLimits(partial: Partial<Limits>): Limits {
  return {
    autoKinds: [],
    maxAutoSpend: 100,
    quiet: false,
    ...partial,
  };
}

// 1. confidence < 0.4 => skip
Deno.test("low confidence skips", () => {
  const a = makeAction({ confidence: 0.3 });
  const l = makeLimits({});
  assertEquals(boundedAct(a, l), "skip");
});

// 2. message_member never act, asks when confidence >=0.4
Deno.test("message_member asks", () => {
  const a = makeAction({ kind: "message_member", confidence: 0.9 });
  const l = makeLimits({});
  assertEquals(boundedAct(a, l), "ask");
});

// 3. spend act when all conditions met
Deno.test("spend act when allowed", () => {
  const a = makeAction({
    kind: "spend",
    amount: 50,
    reversible: true,
    confidence: 0.85,
  });
  const l = makeLimits({ autoKinds: ["spend"], maxAutoSpend: 100 });
  assertEquals(boundedAct(a, l), "act");
});

// 4. spend asks when amount exceeds limit
Deno.test("spend asks when amount too high", () => {
  const a = makeAction({
    kind: "spend",
    amount: 150,
    reversible: true,
    confidence: 0.9,
  });
  const l = makeLimits({ autoKinds: ["spend"], maxAutoSpend: 100 });
  assertEquals(boundedAct(a, l), "ask");
});

// 5. spend asks when amount missing
Deno.test("spend asks when amount missing", () => {
  const a = makeAction({
    kind: "spend",
    reversible: true,
    confidence: 0.9,
  });
  const l = makeLimits({ autoKinds: ["spend"], maxAutoSpend: 100 });
  assertEquals(boundedAct(a, l), "ask");
});

// 6. quiet mode downgrades act to suggest
Deno.test("quiet downgrades act to suggest", () => {
  const a = makeAction({
    kind: "remind",
    reversible: true,
    confidence: 0.75,
  });
  const l = makeLimits({ autoKinds: ["remind"], quiet: true });
  assertEquals(boundedAct(a, l), "suggest");
});

// 7. autoKinds rule acts when reversible and confidence >=0.7
Deno.test("autoKinds act when conditions met", () => {
  const a = makeAction({
    kind: "reorder",
    reversible: true,
    confidence: 0.72,
  });
  const l = makeLimits({ autoKinds: ["reorder"] });
  assertEquals(boundedAct(a, l), "act");
});

// 8. irreversible actions never act, fall back to suggest/ask
Deno.test("irreversible action does not act", () => {
  const a = makeAction({
    kind: "reorder",
    reversible: false,
    confidence: 0.9,
  });
  const l = makeLimits({ autoKinds: ["reorder"] });
  // confidence >=0.6 leads to suggest per rule 6
  assertEquals(boundedAct(a, l), "suggest");
});

// 9. fallback suggest when confidence >=0.6 but not enough for act
Deno.test("fallback suggest", () => {
  const a = makeAction({
    kind: "move_task",
    reversible: true,
    confidence: 0.65,
  });
  const l = makeLimits({});
  assertEquals(boundedAct(a, l), "suggest");
});

// 10. fallback ask when confidence <0.6 and not caught earlier
Deno.test("fallback ask", () => {
  const a = makeAction({
    kind: "move_task",
    reversible: true,
    confidence: 0.55,
  });
  const l = makeLimits({});
  assertEquals(boundedAct(a, l), "ask");
});
