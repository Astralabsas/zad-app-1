import { assertEquals } from "jsr:@std/assert";
import { answerFromScope, AgentQuestion, Fact } from "./agentAsk.ts";

const mockQ: AgentQuestion = { fromAlias: "alice", domain: "work", text: "status?" };

Deno.test("answerFromScope - not allowed returns not_allowed and no facts", () => {
  const facts: Fact[] = [{ note: "secret", source: "vault", at: "2023-01-01T00:00:00Z" }];
  const result = answerFromScope(mockQ, false, facts);
  assertEquals(result, { kind: "ask_owner", reason: "not_allowed" });
});

Deno.test("answerFromScope - empty facts or empty notes returns no_facts", () => {
  assertEquals(answerFromScope(mockQ, true, []), { kind: "ask_owner", reason: "no_facts" });
  assertEquals(answerFromScope(mockQ, true, [{ note: " ", source: "x", at: "x" }]), {
    kind: "ask_owner",
    reason: "no_facts",
  });
});

Deno.test("answerFromScope - ordering and formatting", () => {
  const facts: Fact[] = [
    { note: "Old", source: "S1", at: "2020-01-01T00:00:00Z" },
    { note: "Newest", source: "S2", at: "2023-01-01T00:00:00Z" },
    { note: "Middle", source: "S3", at: "2022-01-01T00:00:00Z" },
    { note: "Invalid Date", source: "S4", at: "not-a-date" },
  ];

  const result = answerFromScope(mockQ, true, facts);
  
  if (result.kind !== "answer") throw new Error("Expected answer");

  // Should be Newest (2023), Middle (2022), Old (2020). Invalid Date is last and capped out.
  assertEquals(result.facts.length, 3);
  assertEquals(result.facts[0].note, "Newest");
  assertEquals(result.facts[1].note, "Middle");
  assertEquals(result.facts[2].note, "Old");
  assertEquals(result.text, "Newest، Middle، Old (من S2)");
});

Deno.test("answerFromScope - unparsable date goes last", () => {
  const facts: Fact[] = [
    { note: "Bad Date", source: "S1", at: "invalid" },
    { note: "Good Date", source: "S2", at: "2023-01-01T00:00:00Z" },
  ];

  const result = answerFromScope(mockQ, true, facts);
  
  if (result.kind !== "answer") throw new Error("Expected answer");
  assertEquals(result.facts[0].note, "Good Date");
  assertEquals(result.facts[1].note, "Bad Date");
});

Deno.test("answerFromScope - caps at 3 facts", () => {
  const facts: Fact[] = [
    { note: "1", source: "S", at: "2023-01-04T00:00:00Z" },
    { note: "2", source: "S", at: "2023-01-03T00:00:00Z" },
    { note: "3", source: "S", at: "2023-01-02T00:00:00Z" },
    { note: "4", source: "S", at: "2023-01-01T00:00:00Z" },
  ];

  const result = answerFromScope(mockQ, true, facts);
  if (result.kind !== "answer") throw new Error("Expected answer");
  assertEquals(result.facts.length, 3);
  assertEquals(result.text, "1، 2، 3 (من S)");
});
