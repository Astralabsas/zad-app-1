import { assertEquals } from "jsr:@std/assert@1";
import { sharedFactLines, SharedFact } from "./sharedFactLines.ts";

Deno.test("sharedFactLines - basic filtering and formatting", () => {
  const facts: SharedFact[] = [
    { note: "Valid note", shared_by: "Alice", last_seen: "2023-01-01" },
    { note: "no", shared_by: "Bob" }, // too short
    { note: "  ", shared_by: "Charlie" }, // too short
  ];
  const result = sharedFactLines(facts);
  assertEquals(result, ["- Valid note (من Alice)"]);
});

Deno.test("sharedFactLines - deduplication logic (evidence count wins)", () => {
  const facts: SharedFact[] = [
    { note: "Same Note", shared_by: "A", evidence_count: 1 },
    { note: "Same  Note", shared_by: "B", evidence_count: 5 },
  ];
  const result = sharedFactLines(facts);
  assertEquals(result.length, 1);
  assertEquals(result[0], "- Same  Note (من B)");
});

Deno.test("sharedFactLines - deduplication logic (newer date wins tie)", () => {
  const facts: SharedFact[] = [
    { note: "Tie", shared_by: "Old", evidence_count: 2, last_seen: "2020-01-01" },
    { note: "Tie", shared_by: "New", evidence_count: 2, last_seen: "2023-01-01" },
  ];
  const result = sharedFactLines(facts);
  assertEquals(result[0], "- Tie (من New)");
});

Deno.test("sharedFactLines - sorting (date desc, then evidence desc)", () => {
  const facts: SharedFact[] = [
    { note: "Old High Evidence", shared_by: "A", evidence_count: 10, last_seen: "2020-01-01" },
    { note: "New Low Evidence", shared_by: "B", evidence_count: 1, last_seen: "2023-01-01" },
    { note: "New High Evidence", shared_by: "C", evidence_count: 5, last_seen: "2023-01-01" },
    { note: "No Date", shared_by: "D", evidence_count: 100, last_seen: null },
  ];
  const result = sharedFactLines(facts);
  // 1. New High (2023, 5)
  // 2. New Low (2023, 1)
  // 3. Old High (2020, 10)
  // 4. No Date (0, 100)
  assertEquals(result[0].includes("New High"), true);
  assertEquals(result[1].includes("New Low"), true);
  assertEquals(result[2].includes("Old High"), true);
  assertEquals(result[3].includes("No Date"), true);
});

Deno.test("sharedFactLines - capping and alias fallback", () => {
  const facts = Array.from({ length: 20 }, (_, i) => ({
    note: `Fact ${i + 10}`,
    shared_by: "",
    last_seen: `2023-01-${(i + 1).toString().padStart(2, "0")}`,
  }));
  const result = sharedFactLines(facts, 5);
  assertEquals(result.length, 5);
  assertEquals(result[0].includes("(من فرد في العيلة)"), true);
  // Check sorting (last index is newest)
  assertEquals(result[0].includes("Fact 29"), true);
});

Deno.test("sharedFactLines - truncation at 200/201 boundary", () => {
  const note200 = "a".repeat(200);
  const note201 = "b".repeat(201);
  const facts: SharedFact[] = [
    { note: note200, shared_by: "A", last_seen: "2023-01-02" },
    { note: note201, shared_by: "B", last_seen: "2023-01-01" },
  ];
  const result = sharedFactLines(facts);
  assertEquals(result[0], `- ${note200} (من A)`);
  assertEquals(result[1], `- ${"b".repeat(200)}… (من B)`);
});
