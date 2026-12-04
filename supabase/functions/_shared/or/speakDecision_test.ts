import { assertEquals } from "jsr:@std/assert@1";
import { confidenceOf, importanceOfPriority, interruptCostOf, speakDecision } from "./speakDecision.ts";

const base = { importance: 0.7, confidence: 0.8, interruptCost: 0, urgent: false, quiet: false };

Deno.test("worth saying at a good time", () => {
  assertEquals(speakDecision(base).why, "worth_it");
});

Deno.test("weak information stays silent", () => {
  const d = speakDecision({ ...base, confidence: confidenceOf({ sent: 20, acted: 0 }) });
  assertEquals([d.speak, d.why], [false, "low_value"]);
});

Deno.test("a bad time silences the least important", () => {
  const d = speakDecision({ ...base, importance: importanceOfPriority(4), interruptCost: interruptCostOf(2, false) });
  assertEquals([d.speak, d.why], [false, "low_value"]);
});

Deno.test("inside the sleep window it waits", () => {
  assertEquals(speakDecision({ ...base, quiet: true }).why, "quiet_hours");
});

Deno.test("urgent is never silenced", () => {
  const d = speakDecision({ importance: 0, confidence: 0, interruptCost: 1, urgent: true, quiet: true });
  assertEquals([d.speak, d.why], [true, "urgent"]);
});

Deno.test("few sends leave the default confidence", () => {
  assertEquals(confidenceOf({ sent: 9, acted: 0 }), 0.8);
  assertEquals(confidenceOf(undefined), 0.8);
});
