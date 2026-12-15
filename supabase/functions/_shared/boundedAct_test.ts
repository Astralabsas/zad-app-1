import { assertEquals } from "jsr:@std/assert@1";
import { boundedAct, Action, Limits } from "./boundedAct.ts";

const defaultLimits: Limits = {
  autoKinds: ["remind", "reorder", "move_task", "spend"],
  maxAutoSpend: 50,
  quiet: false,
};

Deno.test("Rule 1: low confidence (< 0.4) always skips", () => {
  const action: Action = {
    kind: "remind",
    reversible: true,
    confidence: 0.39,
  };
  assertEquals(boundedAct(action, defaultLimits), "skip");

  const spendAction: Action = {
    kind: "spend",
    amount: 10,
    reversible: true,
    confidence: 0.2,
  };
  assertEquals(boundedAct(spendAction, defaultLimits), "skip");
});

Deno.test("Rule 2: message_member never acts and asks when confidence >= 0.4", () => {
  const action: Action = {
    kind: "message_member",
    reversible: true,
    confidence: 0.95,
  };
  assertEquals(boundedAct(action, defaultLimits), "ask");
});

Deno.test("Rule 3: spend acts when within limits, reversible, and confidence >= 0.8", () => {
  const action: Action = {
    kind: "spend",
    amount: 30,
    reversible: true,
    confidence: 0.85,
  };
  assertEquals(boundedAct(action, defaultLimits), "act");
});

Deno.test("Rule 3: spend over limit asks", () => {
  const action: Action = {
    kind: "spend",
    amount: 75,
    reversible: true,
    confidence: 0.9,
  };
  assertEquals(boundedAct(action, defaultLimits), "ask");
});

Deno.test("Rule 3: spend missing amount asks", () => {
  const action: Action = {
    kind: "spend",
    reversible: true,
    confidence: 0.9,
  };
  assertEquals(boundedAct(action, defaultLimits), "ask");
});

Deno.test("Rule 3: spend not in autoKinds asks", () => {
  const limits: Limits = { ...defaultLimits, autoKinds: ["remind"] };
  const action: Action = {
    kind: "spend",
    amount: 10,
    reversible: true,
    confidence: 0.9,
  };
  assertEquals(boundedAct(action, limits), "ask");
});

Deno.test("Rule 4: quiet mode downgrades spend act to suggest", () => {
  const limits: Limits = { ...defaultLimits, quiet: true };
  const action: Action = {
    kind: "spend",
    amount: 25,
    reversible: true,
    confidence: 0.85,
  };
  assertEquals(boundedAct(action, limits), "suggest");
});

Deno.test("Rule 4: quiet mode downgrades general act to suggest", () => {
  const limits: Limits = { ...defaultLimits, quiet: true };
  const action: Action = {
    kind: "remind",
    reversible: true,
    confidence: 0.8,
  };
  assertEquals(boundedAct(action, limits), "suggest");
});

Deno.test("Rule 5: eligible action acts when reversible, in autoKinds, confidence >= 0.7", () => {
  const action: Action = {
    kind: "move_task",
    reversible: true,
    confidence: 0.72,
  };
  assertEquals(boundedAct(action, defaultLimits), "act");
});

Deno.test("Irreversible action never acts (suggests if confidence >= 0.6)", () => {
  const action: Action = {
    kind: "move_task",
    reversible: false,
    confidence: 0.85,
  };
  assertEquals(boundedAct(action, defaultLimits), "suggest");
});

Deno.test("Irreversible action never acts (asks if confidence between 0.4 and 0.6)", () => {
  const action: Action = {
    kind: "move_task",
    reversible: false,
    confidence: 0.5,
  };
  assertEquals(boundedAct(action, defaultLimits), "ask");
});

Deno.test("Rule 6: not in autoKinds suggests when confidence >= 0.6", () => {
  const limits: Limits = { ...defaultLimits, autoKinds: ["reorder"] };
  const action: Action = {
    kind: "remind",
    reversible: true,
    confidence: 0.65,
  };
  assertEquals(boundedAct(action, limits), "suggest");
});

Deno.test("Rule 6: not in autoKinds asks when confidence >= 0.4 and < 0.6", () => {
  const limits: Limits = { ...defaultLimits, autoKinds: ["reorder"] };
  const action: Action = {
    kind: "remind",
    reversible: true,
    confidence: 0.45,
  };
  assertEquals(boundedAct(action, limits), "ask");
});
