import { assertEquals, assert } from "jsr:@std/assert@1";
import { crowdLine, decisionExperience } from "./decisionMemory.ts";

const own = [{ label: "دهب", decided_at: "2026-10-01T00:00:00Z", one_time_cost: 5000, result: "gained" as const, result_value: 400 }];

Deno.test("own decisions are in the context with their outcome", () => {
  const r = decisionExperience("gold", own, 12000, null);
  assertEquals(r.own[0], { label: "دهب", on: "2026-10-01", amount: 5000, result: "كسب", result_value: 400 });
  assertEquals(r.available, 12000);
});

Deno.test("crowd line is absent under 3 households", () => {
  assertEquals(crowdLine("gold", { homes: 2, gained: 2, lost: 0, neutral: 0 }), null);
  assertEquals(decisionExperience("gold", own, 1, null).crowd_line, null);
});

Deno.test("crowd line is present from 3 households, anonymous, with its source", () => {
  const r = decisionExperience("gold", own, 1, { homes: 4, gained: 3, lost: 1, neutral: 0 });
  assert(r.crowd_line!.includes("من تجارب 4 بيوت"));
  assert(r.crowd_line!.includes("75٪"));
  assert(r.crowd_source);
  assert(!JSON.stringify(r).includes("user_id"));
});

Deno.test("the gold question routes to decision_experience", async () => {
  const { intentToolHints } = await import("./specialists.ts");
  assert(intentToolHints("معايا مبلغ أشتري دهب؟").includes("decision_experience"));
});
